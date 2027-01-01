# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Separate host and guest HTTP listeners for the isolated USDX fixtures."""
import argparse
from hashlib import sha256
from http.server import BaseHTTPRequestHandler, HTTPServer
from ipaddress import IPv4Address, IPv4Network
import json
from pathlib import Path
import re
import sqlite3
import subprocess
import sys
from threading import Event, Thread
import time
from urllib.parse import parse_qs, urlsplit

from catalog import MAX_FILTER, MAX_PAGE_SIZE, MAX_QUERY, MAX_SONGS, MIN_PAGE_SIZE, folded, project
from invite_qr import generate
from lobby import LobbyPublisher
from queueing import Room
from suggestions import STATES, Suggestions, suggestion_fields

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / 'local-control'))
from control import Client

KEY = re.compile(r'[A-Za-z0-9_-]{1,48}')
MAX_BODY = 512
HOST_ASSETS = {'/': ('index.html', 'text/html'), '/app.js': ('app.js', 'text/javascript')}
GUEST_ASSETS = {'/': ('guest.html', 'text/html'), '/guest.js': ('guest.js', 'text/javascript'),
                '/guest.css': ('guest.css', 'text/css')}
PRIVATE_LAN = [IPv4Network(net) for net in ('10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16')]
HOST_POSTS = {'/api/start', '/api/queue/start', '/api/queue/discard', '/api/autoplay', '/api/suggestions/review'}
GUEST_POSTS = {'/api/join', '/api/queue', '/api/suggestions'}
DEFAULT_SUGGESTIONS = Path.home() / 'Library/Application Support/Karaflow/suggestions.sqlite3'
START_CODES = {
    'accepted': 200, 'invalid-id': 404, 'busy': 409, 'conflict': 409,
    'not-ready': 409, 'limit': 409, 'selection-failed': 409, 'invalid': 400,
}


class Engine:
    def __init__(self, profile):
        self.profile = profile
        self.catalog_key = None
        self.catalog = []

    def status(self):
        client = Client(self.profile)
        try:
            parts = client.request('status')
            if len(parts) != 9 or parts[0] != 'state':
                raise ValueError('Respuesta de estado incompatible')
            _, phase, run, song, position, last, cause, first, second = parts
            catalog_revision = None
            if first == 'catalog':
                if second == '-' or not KEY.fullmatch(second):
                    raise ValueError('Catálogo de USDX no disponible')
                catalog_revision = second
                key = (client.instance, second)
                if self.catalog_key != key:
                    self.catalog = project(client.catalog(second))
                    self.catalog_key = key
                songs = self.catalog
            else:
                songs = [
                    {'id': opaque_id, 'title': 'Gemelas', 'artist': 'Karaflow', 'variant': variant}
                    for opaque_id, variant in zip((first, second), ('A · 440 Hz', 'B · 660 Hz'))
                    if opaque_id != '-'
                ]
            last_run = int(last)
            return {
                'instance': client.instance,
                'phase': 'ready' if phase == 'lobby' else phase,
                'screen': 'lobby' if phase == 'lobby' else None,
                'active': {'runId': int(run), 'songId': song, 'positionMs': int(position)}
                if int(run) else None,
                'last': {'runId': last_run, 'cause': cause} if last_run else None,
                'catalog': songs,
                'catalogRevision': catalog_revision,
            }
        finally:
            client.close()

    def start(self, request_id, song_id, expected_instance):
        client = Client(self.profile)
        try:
            if client.instance != expected_instance:
                return {'code': 'stale-instance', 'instance': client.instance}, 409
            parts = client.request(f'start {request_id} {song_id}')
            if len(parts) != 2 or parts[0] not in START_CODES:
                raise ValueError('Respuesta de inicio incompatible')
            code, run = parts
            return {'code': code, 'runId': int(run), 'instance': client.instance}, START_CODES[code]
        finally:
            client.close()



class LocalServer(HTTPServer):
    def __init__(self, port, engine=None, *, room=None, guest_address=None, suggestions=None):
        address = guest_address or '127.0.0.1'
        super().__init__((address, port), Handler)
        self.room = room or Room(engine)
        self.suggestions = suggestions
        self.is_host = guest_address is None
        self.host = f'{address}:{self.server_port}'
        self.origin = 'http://' + self.host
        self.invite_qr = None
        self.invite_qr_path = None

    def prepare_invite_qr(self):
        url = self.room.invite_url
        if not self.is_host or not url:
            return
        try:
            self.invite_qr = generate(url)
        except (OSError, ValueError, subprocess.SubprocessError):
            print('No se pudo generar el QR. El enlace de invitados sigue disponible.', file=sys.stderr)
            return
        revision = sha256(url.encode('utf-8')).hexdigest()[:16]
        self.invite_qr_path = f'/invite-{revision}.png'

    def get_request(self):
        connection, address = super().get_request()
        connection.settimeout(3)
        return connection, address

    def handle_error(self, request, client_address):
        if not isinstance(sys.exc_info()[1], ConnectionError):
            super().handle_error(request, client_address)


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        # Exclude browser-supplied paths and headers from logs.
        pass

    def send_content(self, code, media_type, data):
        self.send_response(code)
        charset = '; charset=utf-8' if media_type.startswith('text/') or media_type == 'application/json' else ''
        self.send_header('Content-Type', media_type + charset)
        self.send_header('Content-Length', str(len(data)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('Content-Security-Policy',
                         "default-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'")
        self.end_headers()
        self.wfile.write(data)

    def send_json(self, code, data):
        self.send_content(code, 'application/json', json.dumps(data).encode('utf-8'))

    def valid_host(self):
        if self.headers.get_all('Host') == [self.server.host]:
            return True
        self.send_json(400, {'code': 'invalid-host'})
        return False

    def guest_token(self):
        headers = self.headers.get_all('Authorization', [])
        if len(headers) == 1 and headers[0].startswith('Bearer '):
            token = headers[0][7:]
            # Tokens are 32 URL-safe characters. Bound work before the lookup.
            if re.fullmatch(r'[A-Za-z0-9_-]{32}', token) and token in self.server.room.guests:
                return token
        return None

    def do_GET(self):
        if not self.valid_host():
            return
        assets = HOST_ASSETS if self.server.is_host else GUEST_ASSETS
        shared = {
            '/style.css': ('style.css', 'text/css'),
            '/catalog.js': ('catalog.js', 'text/javascript'),
            '/favicon.png': ('favicon.png', 'image/png'),
            '/apple-touch-icon.png': ('apple-touch-icon.png', 'image/png'),
            '/plus-jakarta-sans-400.woff2': ('plus-jakarta-sans-400.woff2', 'font/woff2'),
            '/plus-jakarta-sans-600.woff2': ('plus-jakarta-sans-600.woff2', 'font/woff2'),
            '/plus-jakarta-sans-700.woff2': ('plus-jakarta-sans-700.woff2', 'font/woff2'),
        }
        if self.path in assets or self.path in shared:
            filename, media_type = assets.get(self.path) or shared[self.path]
            self.send_content(200, media_type, (HERE / filename).read_bytes())
        elif self.server.is_host and self.path == self.server.invite_qr_path:
            self.send_content(200, 'image/png', self.server.invite_qr)
        elif self.path == '/api/status':
            room = self.server.room
            with room.lock:
                if not self.server.is_host and not self.guest_token():
                    data, code = {'code': 'guest-required'}, 401
                else:
                    data, code = room.status(self.server.is_host)
                    if self.server.is_host and self.server.invite_qr_path:
                        data['inviteQr'] = self.server.invite_qr_path
            self.send_json(code, data)
        elif self.path == '/api/catalog' or self.path.startswith('/api/catalog?'):
            self.catalog_response()
        elif self.path == '/api/suggestions':
            if not self.server.is_host:
                self.send_json(403, {'code': 'wrong-role'})
            else:
                code, data = self.suggestion_response()
                self.send_json(code, data)
        else:
            self.send_json(404, {'code': 'not-found'})

    def catalog_response(self):
        try:
            raw = urlsplit(self.path).query
            args = parse_qs(raw, keep_blank_values=True, max_num_fields=7,
                            strict_parsing=True, errors='strict') if raw else {}
            q = args.get('q', [''])
            offset = args.get('offset', ['0'])
            page_size = args.get('pageSize')
            filters = [args.get(name, ['']) for name in ('language', 'genre', 'decade', 'format')]
            if (set(args) - {'q', 'offset', 'pageSize', 'language', 'genre', 'decade', 'format'}
                    or len(q) != 1 or len(q[0]) > MAX_QUERY
                    or len(offset) != 1 or not re.fullmatch(r'[0-9]{1,4}', offset[0])
                    or int(offset[0]) > MAX_SONGS
                    or (page_size is not None and (
                        len(page_size) != 1 or not re.fullmatch(r'[0-9]{1,3}', page_size[0])
                        or not MIN_PAGE_SIZE <= int(page_size[0]) <= MAX_PAGE_SIZE))
                    or any(len(value) != 1 or len(value[0]) > MAX_FILTER for value in filters)):
                raise ValueError()
            language, genre, decade, format_filter = (folded(value[0].strip()) for value in filters)
            size = int(page_size[0]) if page_size is not None else None
        except ValueError:
            self.send_json(400, {'code': 'invalid-search'})
            return
        room = self.server.room
        with room.lock:
            if not self.server.is_host and not self.guest_token():
                data, code = {'code': 'guest-required'}, 401
            else:
                data, code = room.find_songs(q[0], int(offset[0]), language, genre, decade, format_filter,
                                             guest=not self.server.is_host, page_size=size)
        self.send_json(code, data)

    def do_POST(self):
        if not self.valid_host():
            return
        endpoints = HOST_POSTS if self.server.is_host else GUEST_POSTS
        if self.path not in endpoints:
            if self.path in HOST_POSTS | GUEST_POSTS:
                self.send_json(403, {'code': 'wrong-role'})
            else:
                self.send_json(404, {'code': 'not-found'})
            return
        if self.headers.get_all('Origin') != [self.server.origin]:
            self.send_json(403, {'code': 'invalid-origin'})
            return
        body = self.read_body()
        if body is not None:
            if self.path.startswith('/api/suggestions'):
                code, data = self.suggestion_response(body)
            else:
                code, data = self.dispatch(body)
            self.send_json(code, data)

    def suggestion_response(self, body=None):
        store = self.server.suggestions
        if not store:
            return 503, {'code': 'suggestions-unavailable'}
        try:
            if body is None:
                return 200, store.list()
            if self.server.is_host:
                suggestion_id, state = body.get('id'), body.get('state')
                if (set(body) != {'id', 'state'} or type(suggestion_id) is not int
                        or not 1 <= suggestion_id < 2**53 or state not in STATES):
                    return 400, {'code': 'invalid-body'}
                data, code = store.review(suggestion_id, state)
            else:
                with self.server.room.lock:
                    token = self.guest_token()
                if not token:
                    return 401, {'code': 'guest-required'}
                title, artist = suggestion_fields(body)
                data, code = store.add(title, artist, token)
            return code, data
        except ValueError:
            return 400, {'code': 'invalid-body'}
        except sqlite3.Error:
            return 503, {'code': 'suggestions-unavailable'}

    def read_body(self):
        lengths = self.headers.get_all('Content-Length', [])
        content_types = self.headers.get_all('Content-Type', [])
        if (len(content_types) != 1 or content_types[0].lower() != 'application/json'
                or 'Transfer-Encoding' in self.headers):
            self.send_json(415, {'code': 'invalid-content-type'})
            return
        if len(lengths) != 1 or not re.fullmatch(r'[0-9]{1,5}', lengths[0]):
            self.send_json(400, {'code': 'invalid-length'})
            return
        length = int(lengths[0])
        if length > (2048 if self.path == '/api/suggestions' else MAX_BODY):
            self.send_json(413, {'code': 'body-too-large'})
            return
        try:
            raw = self.rfile.read(length)
            if len(raw) != length:
                raise ValueError()
            body = json.loads(raw)
            if not isinstance(body, dict):
                raise ValueError()
            return body
        except (ValueError, RecursionError, TimeoutError):
            self.send_json(400, {'code': 'invalid-body'})

    def dispatch(self, body):
        room = self.server.room
        with room.lock:
            if self.path == '/api/join':
                if set(body) != {'invite'}:
                    return 400, {'code': 'invalid-body'}
                data, code = room.join(body['invite'])
            elif self.path == '/api/autoplay':
                if set(body) != {'enabled'} or type(body['enabled']) is not bool:
                    return 400, {'code': 'invalid-body'}
                data, code = room.set_auto(body['enabled'])
            elif self.path in ('/api/queue/start', '/api/queue/discard'):
                turn_id = body.get('turnId')
                if (set(body) != {'turnId'} or not isinstance(turn_id, str)
                        or not re.fullmatch(r'[a-f0-9]{32}', turn_id)):
                    return 400, {'code': 'invalid-body'}
                if self.path.endswith('/discard'):
                    data, code = room.discard(turn_id)
                else:
                    data, code = room.start_turn(turn_id)
            else:
                token = self.guest_token() if not self.server.is_host else None
                if not self.server.is_host and not token:
                    return 401, {'code': 'guest-required'}
                if set(body) != {'instance', 'requestId', 'songId'}:
                    return 400, {'code': 'invalid-body'}
                request_id, song_id, instance = body['requestId'], body['songId'], body['instance']
                if (not all(isinstance(v, str) and KEY.fullmatch(v) for v in (request_id, song_id))
                        or not isinstance(instance, str) or not re.fullmatch(r'[a-f0-9]{32}', instance)):
                    return 400, {'code': 'invalid-body'}
                if token:
                    data, code = room.enqueue(token, request_id, instance, song_id)
                else:
                    data, code = room.direct_start(request_id, song_id, instance)
        return code, data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('profile', type=Path, help='Directorio de sesión del lanzador de USDX')
    parser.add_argument('--port', type=int, default=8765, help='0 para elegir un puerto libre')
    parser.add_argument('--guest-address', type=IPv4Address, help='IPv4 privada del Mac en la LAN')
    parser.add_argument('--guest-port', type=int, default=8766)
    parser.add_argument('--suggestions-db', type=Path, default=DEFAULT_SUGGESTIONS,
                        help='Archivo SQLite para las sugerencias entre sesiones')
    args = parser.parse_args()
    if args.guest_address and not any(args.guest_address in net for net in PRIVATE_LAN):
        parser.error('--guest-address debe ser una IPv4 privada de la LAN')
    room = Room(Engine(args.profile))
    suggestions = Suggestions(args.suggestions_db.expanduser())
    with LocalServer(args.port, room=room, suggestions=suggestions) as host:
        if not args.guest_address:
            print(host.origin, flush=True)
            run(host, LobbyPublisher(args.profile, None, None))
            return
        with LocalServer(args.guest_port, room=room, guest_address=str(args.guest_address), suggestions=suggestions) as guest:
            room.guest_origin = guest.origin
            host.prepare_invite_qr()
            worker = Thread(target=guest.serve_forever)
            worker.start()
            print(host.origin, flush=True)
            try:
                run(host, LobbyPublisher(args.profile, host.invite_qr_path, host.invite_qr))
            finally:
                guest.shutdown()
                worker.join()


def run(server, lobby=None):
    stop = Event()

    def schedule():
        last_publish = float('-inf')
        while not stop.wait(.25):
            with server.room.lock:
                server.room.auto_tick()
                now = time.monotonic()
                if lobby and now - last_publish >= 1:
                    try:
                        lobby.publish(server.room)
                    except OSError:
                        # The TV presentation must never block the web/engine session.
                        pass
                    last_publish = now

    scheduler = Thread(target=schedule)
    scheduler.start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        stop.set()
        scheduler.join()
        if lobby:
            lobby.close()


if __name__ == '__main__':
    main()
