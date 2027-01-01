# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Ephemeral guest requests and FIFO playback ownership."""
from dataclasses import dataclass
import hmac
import math
import secrets
from threading import RLock
import time
from typing import Optional
from uuid import uuid4

from catalog import GUEST_PAGE_SIZE, PAGE_SIZE, search

ENGINE_ERRORS = (OSError, EOFError, ValueError, RuntimeError)
MAX_GUESTS = 32
MAX_REQUESTS = 128
MAX_QUEUE = 24
MAX_PER_GUEST = 4
LOBBY_SECONDS = 10
RESULTS_TIMEOUT = 18
START_GRACE = 3


@dataclass
class Turn:
    id: str
    guest: str
    instance: str
    song: dict
    phase: str = 'waiting'
    run_id: int = 0

    def public(self):
        return {'id': self.id, 'song': self.song, 'phase': self.phase, 'runId': self.run_id}


@dataclass
class Advance:
    turn_id: str
    instance: str
    run_id: int
    expires: float
    deadline: Optional[float] = None


class Room:
    def __init__(self, engine, clock=time.monotonic):
        self.engine = engine
        self.clock = clock
        self.auto_enabled = False
        self.advance = None
        self.auto_issue = None
        self.direct_run = None
        self.lock = RLock()
        self.invite = secrets.token_urlsafe(24)
        self.guest_origin = None
        self.guests = {}
        self.requests = {}
        self.queue = []
        self.last_turn = None
        self.snapshot = None
        self.last_read = float('-inf')

    @property
    def invite_url(self):
        return self.guest_origin + '/#' + self.invite if self.guest_origin else None

    def join(self, invite):
        if not isinstance(invite, str) or not invite.isascii() or not hmac.compare_digest(invite, self.invite):
            return {'code': 'invalid-invite'}, 403
        if len(self.guests) >= MAX_GUESTS:
            return {'code': 'guest-limit', 'limit': MAX_GUESTS}, 429
        token = secrets.token_urlsafe(24)
        self.guests[token] = float('-inf')
        return {'token': token}, 201

    def refresh(self, force=False):
        now = self.clock()
        if force or now - self.last_read >= .5:
            try:
                self.snapshot = self.engine.status()
            except ENGINE_ERRORS:
                self.snapshot = None
            self.last_read = self.clock()
        if self.snapshot:
            self.reconcile(self.snapshot)
        elif self.advance:
            self.stop_advance('engine-unavailable')
        return self.snapshot

    def reconcile(self, state):
        ids = {song['id'] for song in state['catalog']}
        closed = None
        for turn in self.queue[:]:
            if turn.instance != state['instance']:
                if turn.phase in ('playing', 'starting'):
                    self.finish(turn, 'interrupted')
                else:
                    turn.phase = 'stale'
            elif turn.phase == 'playing':
                last = state['last']
                if last and last['runId'] == turn.run_id:
                    self.finish(turn, last['cause'])
                    if last['cause'] == 'natural':
                        closed = (turn.instance, turn.run_id)
                elif last and last['runId'] > turn.run_id:
                    self.finish(turn, 'unknown')
            elif turn.phase == 'waiting' and turn.song['id'] not in ids:
                turn.phase = 'stale'
        if self.advance and (not self.queue or self.queue[0].id != self.advance.turn_id
                             or self.queue[0].phase != 'waiting'):
            self.stop_advance('state-changed')

        if self.direct_run:
            instance, run = self.direct_run
            last = state['last']
            if state['instance'] != instance or (last and last['runId'] >= run):
                if state['instance'] == instance and last == {'runId': run, 'cause': 'natural'}:
                    closed = self.direct_run
                self.direct_run = None
        if closed and self.auto_enabled and self.queue and self.queue[0].phase == 'waiting':
            instance, run = closed
            self.advance = Advance(self.queue[0].id, instance, run,
                                   self.clock() + RESULTS_TIMEOUT)
            self.auto_issue = None

    def set_auto(self, enabled):
        self.refresh()
        if self.auto_enabled != enabled:
            self.auto_enabled = enabled
            self.stop_advance()
        return {'enabled': enabled}, 200

    def stop_advance(self, reason=None):
        self.advance = None
        self.auto_issue = reason

    def auto_tick(self):
        if not self.auto_enabled or not (self.advance or self.direct_run or (
                self.queue and self.queue[0].phase == 'playing')):
            return
        state = self.refresh()
        plan = self.advance
        if not state or not plan:
            return
        if (state['instance'] != plan.instance or state['active']
                or state['last'] != {'runId': plan.run_id, 'cause': 'natural'}
                or not self.queue or self.queue[0].id != plan.turn_id
                or self.queue[0].phase != 'waiting'):
            self.stop_advance('state-changed')
            return
        now = self.clock()
        phase = state['phase']
        if now >= plan.expires:
            self.stop_advance('selector-unavailable')
            return
        in_lobby = phase == 'ready' and state.get('screen') == 'lobby'
        if plan.deadline is None:
            if in_lobby:
                plan.deadline = now + LOBBY_SECONDS
                plan.expires = plan.deadline + START_GRACE
            return
        if not in_lobby:
            self.stop_advance('state-changed')
            return
        if now >= plan.deadline:
            self.stop_advance()
            data, _ = self.start_turn(plan.turn_id)
            if data['code'] != 'accepted':
                self.stop_advance(data['code'])

    def auto_status(self, host):
        plan = self.advance if self.queue and self.queue[0].phase == 'waiting' else None
        data = {'enabled': self.auto_enabled, 'next': self.queue[0].song if plan else None,
                'seconds': max(0, math.ceil(plan.deadline - self.clock()))
                if plan and plan.deadline is not None else None}
        if host:
            data['issue'] = self.auto_issue
        return data

    def finish(self, turn, cause):
        turn.phase = cause
        self.queue.remove(turn)
        self.last_turn = turn.public()

    def status(self, host):
        state = self.refresh()
        # The host-only panel can still check its queue when the engine is absent.
        if not state and not self.guest_origin:
            return {'code': 'engine-unavailable'}, 503
        state = state or {'instance': None, 'phase': 'offline', 'active': None,
                          'last': None, 'catalog': []}
        public = {**state, 'queue': [turn.public() for turn in self.queue],
                  'lastTurn': self.last_turn, 'autoplay': self.auto_status(host)}
        if state.get('catalogRevision'):
            public['catalog'] = []
            public['catalogCount'] = len(state['catalog'])
        if host and self.guest_origin:
            public['inviteUrl'] = self.invite_url
        return public, 200

    def find_songs(self, query, offset, language='', genre='', decade='', format_filter='', *,
                   guest=False, page_size=None):
        state = self.refresh()
        if not state:
            return {'code': 'engine-unavailable'}, 503
        size = page_size if page_size is not None else (GUEST_PAGE_SIZE if guest else PAGE_SIZE)
        return {**search(state['catalog'], query, offset, language, genre, decade, format_filter,
                         page_size=size),
                'instance': state['instance'], 'catalogRevision': state.get('catalogRevision')}, 200

    def enqueue(self, guest, request_id, instance, song_id):
        key = guest, request_id
        existing = self.requests.get(key)
        if existing:
            if (existing.instance, existing.song['id']) != (instance, song_id):
                return {'code': 'conflict'}, 409
            return {'turn': existing.public()}, 200
        duplicate = next((turn for turn in self.queue
                          if turn.instance == instance and turn.song['id'] == song_id
                          and turn.phase in ('waiting', 'starting', 'playing')), None)
        if duplicate:
            return {'code': 'already-queued', 'turn': duplicate.public()}, 409
        now = self.clock()
        if now - self.guests[guest] < .35:
            return {'code': 'slow-down'}, 429
        self.guests[guest] = now
        if len(self.requests) >= MAX_REQUESTS:
            return {'code': 'session-request-limit', 'limit': MAX_REQUESTS}, 429
        if sum(turn.guest == guest for turn in self.queue) >= MAX_PER_GUEST:
            return {'code': 'guest-queue-limit', 'limit': MAX_PER_GUEST}, 429
        if len(self.queue) >= MAX_QUEUE:
            return {'code': 'queue-limit', 'limit': MAX_QUEUE}, 429
        state = self.refresh(force=True)
        if not state:
            return {'code': 'engine-unavailable'}, 503
        if instance != state['instance']:
            return {'code': 'stale-instance'}, 409
        song = next((s for s in state['catalog'] if s['id'] == song_id), None)
        if not song:
            return {'code': 'invalid-id'}, 404
        turn = Turn(uuid4().hex, guest, instance, song)
        self.queue.append(turn)
        self.requests[key] = turn
        return {'turn': turn.public()}, 201

    def start_turn(self, turn_id):
        state = self.refresh(force=True)
        if not self.queue or self.queue[0].id != turn_id:
            completed = next((turn for turn in self.requests.values()
                              if turn.id == turn_id and turn.run_id), None)
            if completed:
                return {'code': 'accepted', 'runId': completed.run_id}, 200
            return {'code': 'not-head'}, 409
        turn = self.queue[0]
        if turn.phase == 'playing':
            return {'code': 'accepted', 'runId': turn.run_id}, 200
        if not state:
            return {'code': 'start-unconfirmed' if turn.phase == 'starting' else 'engine-unavailable'}, 503
        if turn.phase == 'stale':
            return {'code': 'stale-turn'}, 409
        if turn.phase == 'waiting' and state['phase'] != 'ready':
            return {'code': 'not-ready'}, 409
        self.stop_advance()
        turn.phase = 'starting'
        try:
            response, status = self.engine.start(turn.id, turn.song['id'], turn.instance)
        except ENGINE_ERRORS:
            return {'code': 'start-unconfirmed'}, 503
        self.last_read = float('-inf')
        if response['code'] == 'accepted':
            turn.run_id = response['runId']
            turn.phase = 'playing'
        elif response['code'] in ('invalid-id', 'stale-instance'):
            turn.phase = 'stale'
        else:
            turn.phase = 'waiting'
        return response, status

    def discard(self, turn_id):
        self.refresh()
        if not self.queue or self.queue[0].id != turn_id or self.queue[0].phase != 'stale':
            return {'code': 'not-stale'}, 409
        self.finish(self.queue[0], 'discarded')
        return {'code': 'discarded'}, 200

    def direct_start(self, request_id, song_id, instance):
        state = self.refresh()
        if self.queue:
            return {'code': 'queue-first'}, 409
        try:
            result, code = self.engine.start(request_id, song_id, instance)
            last = state['last'] if state and state['instance'] == instance else None
            if result['code'] == 'accepted' and (not last or result['runId'] > last['runId']):
                self.direct_run = (instance, result['runId'])
            return result, code
        except ENGINE_ERRORS:
            return {'code': 'start-unconfirmed'}, 503
        finally:
            self.last_read = float('-inf')
