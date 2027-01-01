# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Integration tests for the HTTP bridge using a local protocol double."""
from contextlib import contextmanager
import http.client
import json
from pathlib import Path
import socketserver
from tempfile import TemporaryDirectory
from threading import Thread
import unittest

from server import Engine, LocalServer
from catalog import project, search
from queueing import Room
from suggestions import Suggestions


class Wire(socketserver.StreamRequestHandler):
    def handle(self):
        token = self.server.token
        self.request.settimeout(3)
        if self.rfile.readline() != f'auth {token}\n'.encode():
            return
        self.wfile.write(b'ok 1\n')
        line = self.rfile.readline().decode().split()
        if line == ['status']:
            state = self.server.state
            self.wfile.write(f'state {state} variant-a variant-b\n'.encode())
        elif line and line[0] == 'start':
            _, request_id, song_id = line
            if self.server.fail_after_accept:
                self.server.fail_after_accept = False
                self.server.requests[request_id] = song_id
                return
            existing = self.server.requests.get(request_id)
            if existing and existing != song_id:
                self.wfile.write(b'conflict 0\n')
            elif existing:
                self.wfile.write(b'accepted 1\n')
            elif song_id not in ('variant-a', 'variant-b'):
                self.wfile.write(b'invalid-id 0\n')
            else:
                self.server.requests[request_id] = song_id
                self.wfile.write(b'accepted 1\n')


@contextmanager
def serve(server):
    with server:
        thread = Thread(target=server.serve_forever, kwargs={'poll_interval': .02})
        thread.start()
        try:
            yield server
        finally:
            server.shutdown()
            thread.join()


class WebTest(unittest.TestCase):
    def test_roundtrip(self):
        with TemporaryDirectory() as directory:
            profile = Path(directory)
            with serve(socketserver.TCPServer(('127.0.0.1', 0), Wire)) as wire:
                wire.token = 'a' * 64
                wire.state = 'ready 0 - 0 0 -'
                wire.requests = {}
                wire.fail_after_accept = False
                session = profile / 'session'

                def publish():
                    session.write_text(json.dumps([wire.server_address[1], wire.token]))

                publish()
                with serve(LocalServer(0, Engine(profile))) as web:
                    def request(method, route, payload=None, headers=None):
                        with_connection = http.client.HTTPConnection(web.host, timeout=6)
                        try:
                            with_connection.request(method, route, payload, headers or {})
                            response = with_connection.getresponse()
                            content = response.read()
                            if response.headers['Content-Type'].startswith('application/json'):
                                content = json.loads(content)
                            return response.status, content
                        finally:
                            with_connection.close()

                    def get_status():
                        web.room.last_read = float('-inf')
                        code, state = request('GET', '/api/status')
                        self.assertEqual(code, 200)
                        return state

                    def post(body, origin=None):
                        return request('POST', '/api/start', json.dumps(body),
                                       {'Origin': origin or web.origin, 'Content-Type': 'application/json'})

                    self.assertIn(b'Control local', request('GET', '/')[1])
                    self.assertEqual(request('GET', '/app.js')[0], 200)
                    self.assertEqual(request('GET', '/session')[0], 404)
                    self.assertEqual(request('GET', '/api/status', headers={'Host': 'other.test'})[0], 400)
                    initial = get_status()
                    self.assertEqual(initial['phase'], 'ready')
                    self.assertEqual([song['id'] for song in initial['catalog']], ['variant-a', 'variant-b'])
                    self.assertNotIn(wire.token, json.dumps(initial))
                    order = {'instance': initial['instance'], 'requestId': 'turn1', 'songId': 'variant-a'}
                    self.assertEqual(post(order, 'http://other.test')[0], 403)
                    self.assertEqual(post(dict(order, songId='a\nb'))[0], 400)
                    self.assertEqual(post(dict(order, songId='x' * 512))[0], 413)
                    self.assertEqual(wire.requests, {})
                    self.assertEqual(post(dict(order, songId='not-in-catalog'))[0], 404)
                    wire.fail_after_accept = True
                    self.assertEqual(post(order), (503, {'code': 'start-unconfirmed'}))
                    self.assertEqual(post(order)[1]['runId'], 1)
                    self.assertEqual(post(dict(order, songId='variant-b'))[0], 409)
                    self.assertEqual(wire.requests, {'turn1': 'variant-a'})
                    wire.state = 'playing 1 variant-a 500 0 -'
                    self.assertEqual(get_status()['active']['positionMs'], 500)
                    wire.state = 'unavailable 0 - 0 1 natural'
                    self.assertEqual(get_status()['last'], {'runId': 1, 'cause': 'natural'})

                # A restarted web process reads the current snapshot from the same wire.
                with serve(LocalServer(0, Engine(profile))) as web:
                    self.assertEqual(get_status()['last'], {'runId': 1, 'cause': 'natural'})
                    wire.token = 'b' * 64
                    publish()
                    self.assertNotEqual(get_status()['instance'], initial['instance'])
                    self.assertEqual(post(order)[1]['code'], 'stale-instance')
                    session.unlink()
                    web.room.last_read = float('-inf')
                    self.assertEqual(request('GET', '/api/status')[0], 503)


class QueueEngine:
    def __init__(self):
        self.instance = 'a' * 32
        self.catalog = [{'id': key, 'title': 'Gemelas', 'artist': 'Karaflow', 'variant': key}
                        for key in ('A', 'B')]
        self.active = None
        self.last = None
        self.starts = {}

    def status(self):
        return {'instance': self.instance, 'phase': 'playing' if self.active else 'ready',
                'active': self.active, 'last': self.last, 'catalog': self.catalog}

    def start(self, request_id, song_id, instance):
        if request_id not in self.starts:
            self.starts[request_id] = len(self.starts) + 1
            self.active = {'runId': self.starts[request_id], 'songId': song_id, 'positionMs': 0}
        return {'code': 'accepted', 'runId': self.starts[request_id], 'instance': instance}, 200

    def finish(self):
        self.last = {'runId': self.active['runId'], 'cause': 'natural'}
        self.active = None


class SuggestionsTest(unittest.TestCase):
    def test_guest_submission_and_host_review_persist_between_sessions(self):
        def call(server, path, body=None, token=None):
            connection = http.client.HTTPConnection(server.host, timeout=6)
            headers = {'Origin': server.origin, 'Content-Type': 'application/json'}
            if token:
                headers['Authorization'] = 'Bearer ' + token
            try:
                connection.request('GET' if body is None else 'POST', path,
                                   None if body is None else json.dumps(body), headers)
                response = connection.getresponse()
                return response.status, json.loads(response.read())
            finally:
                connection.close()

        path = '/api/suggestions'
        review = path + '/review'
        with TemporaryDirectory() as directory:
            database = Path(directory) / 'suggestions.sqlite3'
            store = Suggestions(database)
            room = Room(QueueEngine())
            with serve(LocalServer(0, room=room, suggestions=store)) as host, serve(
                    LocalServer(0, room=room, guest_address='127.0.0.1', suggestions=store)) as guest:
                room.guest_origin = guest.origin
                first = call(guest, '/api/join', {'invite': room.invite})[1]['token']
                second = call(guest, '/api/join', {'invite': room.invite})[1]['token']
                song = {'title': '  Canción   nueva  ', 'artist': 'Beyoncé'}
                self.assertEqual(call(guest, path, song)[0], 401)
                self.assertEqual(call(guest, path, dict(song, title='\ud800'), first)[0], 400)
                self.assertEqual(call(guest, path, song, first)[0], 201)
                equivalent = {'title': 'cancion nueva', 'artist': 'BEYONCE'}
                self.assertEqual(call(guest, path, equivalent, first), (200, {'code': 'already-suggested'}))
                self.assertEqual(call(guest, path, equivalent, second)[0], 201)
                self.assertEqual(call(guest, path, token=first)[0], 403)
                self.assertEqual(call(guest, review, {'id': 1, 'state': 'dismissed'}, first)[0], 403)
                self.assertEqual(room.queue, [])
                rows = call(host, path)[1]['suggestions']
                self.assertEqual(len(rows), 1)
                item = rows[0]
                self.assertEqual((item['title'], item['artist'], item['votes'], item['state']),
                                 ('Canción nueva', 'Beyoncé', 2, 'pending'))
                edit = {'id': item['id'], 'state': 'shortlisted'}
                self.assertEqual(call(host, review, dict(edit, id=True))[0], 400)
                self.assertEqual(call(host, review, edit)[0], 200)
            with serve(LocalServer(0, engine=QueueEngine(), suggestions=Suggestions(database))) as host:
                rows = call(host, path)[1]['suggestions']
                self.assertEqual(rows, [dict(item, state='shortlisted')])
            limited = Suggestions(Path(directory) / 'limit.sqlite3')
            for index in range(20):
                self.assertEqual(limited.add(f'Tema {index}', 'Artista', 'guest-token')[1], 201)
            self.assertEqual(
                limited.add('Tema 20', 'Artista', 'guest-token'),
                ({'code': 'suggestion-limit', 'limit': 20}, 429),
            )


class QueueTest(unittest.TestCase):
    def test_invite_qr_is_host_only(self):
        from unittest.mock import patch

        room = Room(QueueEngine())
        with serve(LocalServer(0, room=room)) as host, serve(
                LocalServer(0, room=room, guest_address='127.0.0.1')) as guest:
            room.guest_origin = guest.origin
            fixture = b'\x89PNG\r\n\x1a\n'
            with patch('server.generate', return_value=fixture) as generate:
                host.prepare_invite_qr()
                generate.assert_called_once_with(room.invite_url)
            path = host.invite_qr_path

            def get(server, route):
                connection = http.client.HTTPConnection(server.host, timeout=6)
                try:
                    connection.request('GET', route)
                    response = connection.getresponse()
                    return response.status, dict(response.getheaders()), response.read()
                finally:
                    connection.close()

            code, headers, body = get(host, path)
            self.assertEqual((code, body), (200, fixture))
            self.assertEqual(headers['Content-Type'], 'image/png')
            self.assertEqual(headers['Cache-Control'], 'no-store')
            self.assertEqual(get(guest, path)[0], 404)
            self.assertEqual(json.loads(get(host, '/api/status')[2])['inviteQr'], path)
            room.invite = 'new-test-invite'
            with patch('server.generate', return_value=fixture):
                host.prepare_invite_qr()
            self.assertNotEqual(path, host.invite_qr_path)
            self.assertEqual(get(host, path)[0], 404)

    def test_guest_and_host_listeners(self):
        engine = QueueEngine()
        room = Room(engine)
        with serve(LocalServer(0, room=room)) as host, serve(
                LocalServer(0, room=room, guest_address='127.0.0.1')) as guest:
            room.guest_origin = guest.origin

            def call(server, path, body=None, token=None, origin=None):
                connection = http.client.HTTPConnection(server.host, timeout=6)
                headers = {'Origin': origin or server.origin, 'Content-Type': 'application/json'}
                if token:
                    headers['Authorization'] = 'Bearer ' + token
                try:
                    if body is None:
                        connection.request('GET', path, headers=headers)
                    else:
                        connection.request('POST', path, json.dumps(body), headers)
                    response = connection.getresponse()
                    return response.status, json.loads(response.read())
                finally:
                    connection.close()

            def fresh(server=host, token=None):
                room.last_read = float('-inf')
                code, state = call(server, '/api/status', token=token)
                self.assertEqual(code, 200)
                return state

            invite = fresh()['inviteUrl'].split('#')[1]
            self.assertEqual(call(guest, '/api/status')[0], 401)
            self.assertEqual(call(guest, '/api/join', {'invite': invite}, origin='http://other.test')[0], 403)
            self.assertEqual(call(guest, '/api/join', {'invite': 'incorrecta'})[0], 403)
            token1 = call(guest, '/api/join', {'invite': invite})[1]['token']
            token2 = call(guest, '/api/join', {'invite': invite})[1]['token']
            self.assertNotEqual(token1, token2)
            guest_state = fresh(guest, token1)
            self.assertNotIn('inviteUrl', guest_state)
            self.assertNotIn(token1, json.dumps(guest_state))
            order = {'instance': engine.instance, 'requestId': 'same-id', 'songId': 'A'}
            code, first = call(guest, '/api/queue', order, token1)
            self.assertEqual(code, 201)
            self.assertEqual(call(guest, '/api/queue', order, token1), (200, first))
            self.assertEqual(call(guest, '/api/queue', dict(order, songId='B'), token1)[0], 409)
            same_variant = dict(order, requestId='right-away')
            self.assertEqual(call(guest, '/api/queue', same_variant, token1)[0], 409)
            self.assertEqual(call(guest, '/api/queue', dict(same_variant, songId='B'), token1)[0], 429)
            code, duplicate = call(guest, '/api/queue', order, token2)
            self.assertEqual(code, 409)
            self.assertEqual(duplicate, {'code': 'already-queued', 'turn': first['turn']})
            code, second = call(guest, '/api/queue', dict(order, songId='B'), token2)
            self.assertEqual(code, 201)
            first_id = {'turnId': first['turn']['id']}
            second_id = {'turnId': second['turn']['id']}
            self.assertNotEqual(first_id, second_id)
            self.assertEqual(call(guest, '/api/start', order, token1)[0], 403)
            self.assertEqual(call(guest, '/api/queue/start', first_id, token1)[0], 403)
            self.assertEqual(call(guest, '/api/queue/discard', first_id, token1)[0], 403)
            self.assertEqual(call(guest, '/api/autoplay', {'enabled': True}, token1)[0], 403)
            self.assertEqual(call(host, '/api/start', order)[1]['code'], 'queue-first')
            self.assertEqual(call(host, '/api/queue/start', second_id)[1]['code'], 'not-head')
            self.assertEqual(engine.starts, {})
            self.assertEqual(call(host, '/api/queue/start', first_id)[1]['runId'], 1)
            self.assertEqual(call(host, '/api/queue/start', first_id)[1]['runId'], 1)
            self.assertEqual(fresh(guest, token1)['queue'][0]['phase'], 'playing')
            room.guests[token2] = float('-inf')
            self.assertEqual(call(guest, '/api/queue', dict(order, requestId='in-progress'), token2)[1]['code'],
                             'already-queued')
            engine.finish()
            state = fresh()
            self.assertEqual(state['lastTurn']['phase'], 'natural')
            self.assertEqual(state['queue'][0]['id'], second_id['turnId'])
            self.assertIsNone(state['active'])
            self.assertEqual(call(host, '/api/queue/start', first_id)[1]['runId'], 1)
            self.assertEqual(len(engine.starts), 1)
            engine.catalog = [dict(song, id='new-' + song['id']) for song in engine.catalog]
            self.assertEqual(fresh()['queue'][0]['phase'], 'stale')
            self.assertEqual(call(host, '/api/queue/start', second_id)[1]['code'], 'stale-turn')
            self.assertEqual(call(host, '/api/queue/discard', second_id)[1]['code'], 'discarded')
            self.assertEqual(fresh()['queue'], [])
            room.guests[token2] = float('-inf')
            order = dict(order, requestId='after', songId='new-A')
            self.assertEqual(call(guest, '/api/queue', order, token2)[0], 201)

    def test_room_limits_report_distinct_codes(self):
        engine = QueueEngine()
        engine.catalog = [{'id': f's{index}', 'title': f'Canción {index}', 'artist': 'Karaflow', 'variant': 'A'}
                          for index in range(140)]
        now = 10.0
        room = Room(engine, clock=lambda: now)
        tokens = []
        for _ in range(32):
            data, code = room.join(room.invite)
            self.assertEqual(code, 201)
            tokens.append(data['token'])
        self.assertEqual(room.join(room.invite), ({'code': 'guest-limit', 'limit': 32}, 429))
        for index in range(4):
            now += 1
            self.assertEqual(room.enqueue(tokens[0], f'g0-{index}', engine.instance, f's{index}')[1], 201)
        self.assertEqual(room.enqueue(tokens[0], 'g0-fast', engine.instance, 's4'), ({'code': 'slow-down'}, 429))
        now += 1
        self.assertEqual(
            room.enqueue(tokens[0], 'g0-5', engine.instance, 's4'),
            ({'code': 'guest-queue-limit', 'limit': 4}, 429),
        )
        song_index = 4
        for guest_index in range(1, 6):
            for turn_index in range(4):
                now += 1
                self.assertEqual(
                    room.enqueue(tokens[guest_index], f'g{guest_index}-{turn_index}',
                                 engine.instance, f's{song_index}')[1],
                    201,
                )
                song_index += 1
        now += 1
        self.assertEqual(
            room.enqueue(tokens[6], 'over-queue', engine.instance, f's{song_index}'),
            ({'code': 'queue-limit', 'limit': 24}, 429),
        )
        # Clear queue repeatedly until reaching 128 total requests in the session.
        while len(room.requests) < 128:
            room.queue.clear()
            now += 1
            self.assertEqual(
                room.enqueue(tokens[6], f'session-{song_index}', engine.instance, f's{song_index}')[1],
                201,
            )
            song_index += 1
        room.queue.clear()
        now += 1
        self.assertEqual(
            room.enqueue(tokens[7], 'over-session', engine.instance, f's{song_index}'),
            ({'code': 'session-request-limit', 'limit': 128}, 429),
        )


class CatalogTest(unittest.TestCase):
    def test_mobile_search_and_public_projection(self):
        rows = [
            {'id': 'solo', 'title': 'Canción Azul', 'artist': 'Marta Sánchez', 'year': 1995,
             'edition': 'Prueba', 'genre': 'Pop / Reggaeton', 'language': 'Spanish', 'path': '/private/solo.txt'},
            {'id': 'duet', 'title': 'Canción Azul', 'artist': 'Marta Sánchez', 'year': 2021,
             'edition': 'Prueba', 'duet': True, 'genre': 'Reguetón', 'language': 'English', 'path': '/private/dueto.txt'},
            {'id': 'other', 'title': 'Azul', 'artist': 'Otro artista'},
        ]
        songs = project(rows)
        page = search(songs, 'SANCHEZ cancion', 0)
        self.assertEqual(page['total'], 2)
        self.assertEqual({row['id'] for row in page['songs']}, {'solo', 'duet'})
        self.assertTrue(any('Dúo' in row['variant'] for row in page['songs']))
        self.assertTrue(any('Solo' in row['variant'] for row in page['songs']))
        self.assertNotIn('/private/', json.dumps(page))
        self.assertEqual(search(songs, 'otro azul', 0)['total'], 1)
        self.assertEqual(search(songs, 'no encuentra', 0)['songs'], [])
        self.assertEqual(search(songs, 'azul', 0, 'espanol', 'pop')['total'], 1)
        self.assertEqual(search(songs, 'azul', 0, 'ingles', 'pop')['total'], 0)
        self.assertEqual(search(songs, '', 0, genre='regueton')['total'], 2)
        self.assertEqual([x['id'] for x in search(songs, '', 0, genre='__missing__')['songs']], ['other'])
        self.assertEqual([x['id'] for x in search(songs, '', 0, decade='1990s')['songs']], ['solo'])
        self.assertEqual([x['id'] for x in search(songs, '', 0, decade='__missing__')['songs']], ['other'])
        self.assertEqual([x['id'] for x in search(songs, '', 0, format_filter='duo')['songs']], ['duet'])
        self.assertEqual(search(songs, '', 0, format_filter='solo')['total'], 2)
        counts = {x['value']: x['count'] for x in page['facets']['genre']}
        self.assertEqual(counts, {'pop': 1, 'regueton': 2, '__missing__': 1})
        self.assertEqual(search(songs * 20, '', 20)['offset'], 20)
        self.assertEqual(len(search(songs * 20, '', 20)['songs']), 20)
        with self.assertRaises(ValueError):
            project([rows[0], rows[0]])

    def test_real_catalog_route_is_authenticated_and_bounded(self):
        class Library(QueueEngine):
            def status(self):
                return {**super().status(), 'catalogRevision': 'generation'}

        room = Room(Library())
        with serve(LocalServer(0, room=room)) as host, serve(
                LocalServer(0, room=room, guest_address='127.0.0.1')) as guest:
            room.guest_origin = guest.origin
            token = room.join(room.invite)[0]['token']

            def get(server, route, auth=None):
                connection = http.client.HTTPConnection(server.host, timeout=6)
                try:
                    headers = {'Authorization': 'Bearer ' + auth} if auth else {}
                    connection.request('GET', route, headers=headers)
                    reply = connection.getresponse()
                    return reply.status, json.loads(reply.read())
                finally:
                    connection.close()

            code, state = get(host, '/api/status')
            self.assertEqual(code, 200)
            self.assertEqual(state['catalog'], [])
            self.assertEqual(state['catalogCount'], 2)
            self.assertEqual(get(guest, '/api/catalog')[0], 401)
            code, page = get(guest, '/api/catalog?q=gemelas&offset=1', token)
            self.assertEqual(code, 200)
            self.assertEqual(page['total'], 2)
            self.assertEqual(page['songs'][0]['id'], 'B')
            self.assertEqual(page['catalogRevision'], 'generation')
            self.assertEqual(get(guest, '/api/catalog?language=__missing__&genre=__missing__', token)[1]['total'], 2)
            self.assertEqual(get(guest, '/api/catalog?genre=pop', token)[1]['total'], 0)
            self.assertEqual(get(guest, '/api/catalog?decade=__missing__&format=__missing__', token)[1]['total'], 2)
            self.assertEqual(get(guest, '/api/catalog?format=duo', token)[1]['total'], 0)
            for invalid in ('offset=-1', 'offset=8200', 'pageSize=0', 'pageSize=-1', 'pageSize=101',
                            'pageSize=abc', 'pageSize=10&pageSize=20', 'q=A&q=B', 'q=%FF', 'q=' + 'x'*97,
                            'genre=pop&genre=rock', 'language=' + 'x'*121):
                self.assertEqual(get(guest, '/api/catalog?' + invalid, token)[0], 400)
            room.engine.catalog = [dict(room.engine.catalog[0], id=str(index)) for index in range(25)]
            room.last_read = float('-inf')
            for offset, expected in ((0, range(20)), (20, range(20, 25))):
                _, page = get(guest, f'/api/catalog?offset={offset}', token)
                self.assertEqual((page['total'], page['pageSize']), (25, 20))
                self.assertEqual([song['id'] for song in page['songs']], list(map(str, expected)))
            for offset, expected in ((0, range(5)), (5, range(5, 10)), (20, range(20, 25))):
                _, page = get(guest, f'/api/catalog?offset={offset}&pageSize=5', token)
                self.assertEqual((page['total'], page['pageSize']), (25, 5))
                self.assertEqual([song['id'] for song in page['songs']], list(map(str, expected)))
            _, page = get(host, '/api/catalog')
            self.assertEqual((len(page['songs']), page['pageSize']), (20, 20))
            _, page = get(host, '/api/catalog?pageSize=50')
            self.assertEqual((len(page['songs']), page['pageSize']), (25, 50))


class AutoEngine(QueueEngine):
    def __init__(self):
        super().__init__()
        self.idle_phase = 'ready'

    def status(self):
        state = super().status()
        if not self.active:
            state['screen'] = 'lobby' if self.idle_phase == 'lobby' else None
            state['phase'] = 'ready' if self.idle_phase == 'lobby' else self.idle_phase
        return state

    def finish(self, cause='natural', phase='results'):
        super().finish()
        self.idle_phase = phase
        self.last['cause'] = cause



class AutoTest(unittest.TestCase):
    def setUp(self):
        self.engine = AutoEngine()
        self.now = 10
        self.room = Room(self.engine, clock=lambda: self.now)
        token = self.room.join(self.room.invite)[0]['token']
        self.first = self.room.enqueue(token, 'first', self.engine.instance, 'A')[0]['turn']
        self.now += .5
        self.second = self.room.enqueue(token, 'second', self.engine.instance, 'B')[0]['turn']
        self.room.set_auto(True)
        self.assertEqual(self.room.start_turn(self.first['id'])[0]['runId'], 1)

    def advance(self, seconds):
        self.now += seconds
        self.room.last_read = float('-inf')
        self.room.auto_tick()

    def test_waits_for_lobby_and_starts_once(self):
        self.engine.finish(phase='transition')
        self.advance(1)
        self.assertIsNone(self.room.auto_status(True)['seconds'])
        self.engine.idle_phase = 'results'
        self.advance(2)
        self.assertIsNone(self.room.auto_status(True)['seconds'])
        self.engine.idle_phase = 'lobby'
        self.advance(3)
        self.assertEqual(self.room.auto_status(False)['seconds'], 15)
        self.advance(14.9)
        self.assertEqual(len(self.engine.starts), 1)
        self.advance(.1)
        self.assertEqual(self.engine.active['runId'], 2)
        self.advance(1)
        self.assertEqual(len(self.engine.starts), 2)
        self.engine.finish(phase='lobby')
        self.advance(1)
        self.assertIsNone(self.room.advance)

    def test_cancelled_song_does_not_arm(self):
        self.engine.finish(cause='cancelled')
        self.advance(1)
        self.advance(6)
        self.assertEqual(len(self.engine.starts), 1)
        self.assertIsNone(self.room.advance)

    def test_disabling_mid_countdown_stops_it(self):
        self.engine.finish(phase='lobby')
        self.advance(1)
        self.assertEqual(self.room.auto_status(True)['seconds'], 15)
        self.room.set_auto(False)
        self.advance(16)
        self.assertEqual(len(self.engine.starts), 1)
        self.assertIsNone(self.room.advance)

    def test_reload_during_countdown_expires_turn(self):
        self.engine.finish(phase='lobby')
        self.advance(1)
        self.engine.catalog = [dict(song, id='new-' + song['id']) for song in self.engine.catalog]
        self.advance(6)
        self.assertIsNone(self.room.advance)
        self.assertEqual(self.room.queue[0].phase, 'stale')
        self.assertEqual(len(self.engine.starts), 1)


class LobbyTest(unittest.TestCase):
    def test_lobby_projection_is_bounded_and_expires(self):
        from lobby import LobbyPublisher
        from queueing import Turn
        import time

        room = Room(QueueEngine())
        for i in range(8):
            song = dict(room.engine.catalog[0], title=f'Canción {i}', path='/private/test')
            turn = Turn(str(i), 'guest', room.engine.instance, song)
            if i == 0:
                turn.phase = 'playing'
                turn.run_id = 1
            if i == 1:
                turn.phase = 'stale'
            room.queue.append(turn)
        with TemporaryDirectory() as directory:
            profile = Path(directory)
            (profile / 'session').touch()
            name = 'invite-aabbccddeeff1234.png'
            publisher = LobbyPublisher(profile, '/' + name, b'QR')
            publisher.publish(room)
            data = json.loads((profile / 'lobby.json').read_text())
            self.assertEqual(data['qr'], name)
            self.assertEqual((profile / name).read_bytes(), b'QR')
            self.assertEqual([row['title'] for row in data['rows']],
                             [f'Canción {i}' for i in range(2, 7)])
            self.assertNotIn('/private/test', json.dumps(data))
            self.assertLessEqual(data['until'] - int(time.time()), 6)
            self.assertEqual(data['idleRun'], 0)
            publisher.close()
            self.assertFalse((profile / 'lobby.json').exists())
            self.assertFalse((profile / name).exists())


if __name__ == '__main__':
    unittest.main()
