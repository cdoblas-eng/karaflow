# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Persistent nominations for songs to add to the library."""
from contextlib import closing, contextmanager
from datetime import datetime, timezone
from hashlib import sha256
import sqlite3

from catalog import folded

MAX_FIELD = 80
MAX_PER_GUEST = 20
STATES = ('pending', 'shortlisted', 'dismissed')


def suggestion_fields(body):
    if set(body) != {'title', 'artist'}:
        raise ValueError()
    fields = []
    for value in (body['title'], body['artist']):
        if not isinstance(value, str):
            raise ValueError()
        value = ' '.join(value.split())
        if not 1 <= len(value) <= MAX_FIELD or not value.isprintable() or not folded(value):
            raise ValueError()
        fields.append(value)
    return fields


class Suggestions:
    def __init__(self, path):
        path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        self.path = path
        with self.connect() as db:
            db.executescript('''
                CREATE TABLE IF NOT EXISTS suggestions (
                    id INTEGER PRIMARY KEY, title TEXT NOT NULL, artist TEXT NOT NULL,
                    title_key TEXT NOT NULL, artist_key TEXT NOT NULL,
                    state TEXT NOT NULL DEFAULT 'pending', last_suggested TEXT NOT NULL,
                    UNIQUE (title_key, artist_key)
                );
                CREATE TABLE IF NOT EXISTS votes (
                    suggestion_id INTEGER NOT NULL REFERENCES suggestions(id),
                    guest_key TEXT NOT NULL, PRIMARY KEY (suggestion_id, guest_key)
                );
                CREATE INDEX IF NOT EXISTS votes_by_guest ON votes(guest_key);
            ''')

    @contextmanager
    def connect(self):
        with closing(sqlite3.connect(self.path, timeout=1)) as db, db:
            db.row_factory = sqlite3.Row
            db.execute('PRAGMA foreign_keys = ON')
            yield db

    def add(self, title, artist, token):
        key = folded(title), folded(artist)
        guest_key = sha256(token.encode('ascii')).hexdigest()
        now = datetime.now(timezone.utc).isoformat(timespec='seconds')
        with self.connect() as db:
            db.execute('BEGIN IMMEDIATE')
            existing = db.execute('SELECT id FROM suggestions WHERE title_key = ? AND artist_key = ?', key).fetchone()
            if existing and db.execute('SELECT 1 FROM votes WHERE suggestion_id = ? AND guest_key = ?',
                                       (existing['id'], guest_key)).fetchone():
                return {'code': 'already-suggested'}, 200
            if db.execute('SELECT COUNT(*) FROM votes WHERE guest_key = ?', (guest_key,)).fetchone()[0] >= MAX_PER_GUEST:
                return {'code': 'suggestion-limit', 'limit': MAX_PER_GUEST}, 429
            if existing:
                suggestion_id = existing['id']
                db.execute('UPDATE suggestions SET last_suggested = ? WHERE id = ?', (now, suggestion_id))
            else:
                suggestion_id = db.execute('''
                    INSERT INTO suggestions(title, artist, title_key, artist_key, last_suggested)
                    VALUES (?, ?, ?, ?, ?)''', (title, artist, *key, now)).lastrowid
            db.execute('INSERT INTO votes(suggestion_id, guest_key) VALUES (?, ?)', (suggestion_id, guest_key))
        return {'code': 'suggested'}, 201

    def list(self):
        with self.connect() as db:
            rows = db.execute('''
                SELECT s.id, s.title, s.artist, s.state, s.last_suggested AS lastSuggested,
                       COUNT(*) AS votes
                FROM suggestions s JOIN votes v ON v.suggestion_id = s.id
                GROUP BY s.id
                ORDER BY CASE s.state WHEN 'pending' THEN 0 WHEN 'shortlisted' THEN 1 ELSE 2 END,
                         votes DESC, s.last_suggested DESC, s.id DESC
            ''')
            return {'suggestions': [dict(row) for row in rows]}

    def review(self, suggestion_id, state):
        with self.connect() as db:
            result = db.execute('UPDATE suggestions SET state = ? WHERE id = ?', (state, suggestion_id))
            return ({'code': 'reviewed'}, 200) if result.rowcount else ({'code': 'not-found'}, 404)
