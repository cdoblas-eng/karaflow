# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Exercise the compiled Axum server over HTTP and a double of the USDX wire."""
import argparse
from contextlib import contextmanager
import http.client
import json
from pathlib import Path
import signal
import socketserver
import subprocess
import sys
from tempfile import TemporaryDirectory
import time

from suggestions import Suggestions
from test_server import serve


class Wire(socketserver.StreamRequestHandler):
    def handle(self):
        if self.rfile.readline() != b'auth ' + self.server.token.encode() + b'\n':
            return
        self.wfile.write(b'ok 1\n')
        for line in self.rfile:
            message = line.decode().split()
            if message == ['status']:
                self.wfile.write(f'state {self.server.state} catalog fixture\n'.encode())
            elif message == ['catalog', 'fixture']:
                payload = self.server.catalog
                self.wfile.write(f'catalog fixture {len(payload)}\n'.encode() + payload)
            elif message[0:1] == ['start']:
                _, request, _ = message
                run = self.server.starts.setdefault(request, len(self.server.starts) + 1)
                if self.server.lose_response:
                    self.server.lose_response = False
                    return
                self.wfile.write(f'accepted {run}\n'.encode())
            elif message[0:1] in (['pause'], ['resume']):
                action, run = message
                phase, active, song, pos, last, cause = self.server.state.split()
                if active != run or phase not in ('playing', 'paused', 'resuming'):
                    self.wfile.write(b'stale-run 0\n')
                elif action == 'pause':
                    self.server.state = f'paused {active} {song} {pos} {last} {cause}'
                    self.wfile.write(f'paused {run}\n'.encode())
                else:
                    next_phase = 'resuming' if phase in ('paused', 'resuming') else 'playing'
                    self.server.state = f'{next_phase} {active} {song} {pos} {last} {cause}'
                    self.wfile.write(f'{next_phase} {run}\n'.encode())
            elif message == ['reload']:
                self.wfile.write(b'reload-queued 0\n')
            elif message[0:1] in (['skip'], ['cancel']):
                action, run = message
                phase, active, _, _, last, cause = self.server.state.split()
                expected = 'skipped' if action == 'skip' else 'cancelled'
                if last == run and cause == expected:
                    self.wfile.write(f'stopped {run}\n'.encode())
                elif phase not in ('playing', 'paused', 'resuming') or active != run:
                    self.wfile.write(b'stale-run 0\n')
                else:
                    self.server.state = f'results 0 - 0 {run} {expected}'
                    self.wfile.write(f'stopped {run}\n'.encode())


def call(origin, path, body=None, token=None, **extra):
    headers = {'Origin': origin, 'Content-Type': 'application/json', **extra}
    if token:
        headers['Authorization'] = 'Bearer ' + token
    connection = http.client.HTTPConnection(origin.removeprefix('http://'), timeout=5)
    try:
        connection.request('GET' if body is None else 'POST', path,
                           None if body is None else json.dumps(body), headers)
        with connection.getresponse() as response:
            data = response.read()
            if response.headers['Content-Type'].startswith('application/json'):
                data = json.loads(data)
            return response.status, data
    finally:
        connection.close()


@contextmanager
def web(binary, profile, address, *, song_library=None, song_worker=None):
    command = [binary, str(profile), '--port', '0', '--suggestions-db', str(profile / 'suggestions.sqlite3')]
    if address:
        command += ['--guest-address', address, '--guest-port', '0', '--remote-host']
    if song_library is not None:
        command += ['--song-library', str(song_library), '--song-worker', str(song_worker),
                    '--song-python', sys.executable]
    with subprocess.Popen(command, stdout=subprocess.PIPE, text=True) as process:
        try:
            origin = process.stdout.readline().strip()
            assert origin.startswith('http://127.0.0.1:')
            yield origin
        finally:
            process.send_signal(signal.SIGINT)
            assert process.wait(timeout=10) == 0
            assert not (profile / 'lobby.json').exists()
    try:
        call(origin, '/')
    except ConnectionRefusedError:
        pass
    else:
        raise AssertionError('El proceso dejó abierto el panel del anfitrión')


def wait_until(read, predicate, timeout=5):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        value = read()
        if predicate(value):
            return value
        time.sleep(.15)
    raise AssertionError(f'No se observó el cambio: {value}')


def run(binary, address):
    with TemporaryDirectory() as directory:
        profile = Path(directory)
        old_db = Suggestions(profile / 'suggestions.sqlite3')
        old_db.add('Canción nueva', 'Beyoncé', 'token-de-la-version-anterior')
        with serve(socketserver.TCPServer(('127.0.0.1', 0), Wire)) as wire:
            wire.token = 'a' * 64
            wire.state = 'ready 0 - 0 0 -'
            wire.lose_response = True
            wire.starts = {}
            rows = [
                {'id': f'v{index}', 'title': f'Gemelas {index}', 'artist': 'Marta Sánchez', 'genre': 'Pop',
                 'language': 'Spanish', 'duet': index % 2 == 0, 'year': 1996}
                for index in range(8)
            ]
            wire.catalog = json.dumps(rows).encode()
            (profile / 'session').write_text(json.dumps([wire.server_address[1], wire.token]))
            with web(binary, profile, address) as host:
                assert call(host, '/api/status', Host='invalid.test')[0] == 400
                state = call(host, '/api/status')[1]
                assert state['catalogCount'] == 8 and state['catalog'] == []
                assert len(call(host, '/api/catalog')[1]['songs']) == 8
                before = call(host, '/api/suggestions')[1]['suggestions'][0]
                assert before['votes'] == 1 and before['state'] == 'pending'
                guest, invite = state['inviteUrl'].split('/#')
                remote, remote_token = state['hostMobileUrl'].split('/#')
                assert remote != guest and remote_token != invite
                assert call(host, state['hostMobileQr'])[1].startswith(b'\x89PNG\r\n\x1a\n')
                assert call(guest, state['hostMobileQr'])[0] == 404
                assert call(remote, state['hostMobileQr'])[0] == 404
                assert call(remote, '/api/status')[0] == 401
                assert call(remote, '/api/status', token=invite)[0] == 401
                assert 'hostMobileUrl' not in call(remote, '/api/status', token=remote_token)[1]
                assert 'inviteUrl' not in call(remote, '/api/status', token=remote_token)[1]
                assert call(remote, '/api/autoplay', {'enabled': True})[0] == 401
                assert call(remote, '/api/autoplay', {'enabled': True}, remote_token)[1]['enabled']
                assert not call(remote, '/api/autoplay', {'enabled': False}, remote_token)[1]['enabled']
                assert call(remote, '/api/catalog')[0] == 401
                assert len(call(remote, '/api/catalog', token=remote_token)[1]['songs']) == 8
                assert call(remote, '/api/song-sources')[0] == 401
                assert call(remote, '/api/song-sources', token=remote_token)[0] == 404
                assert call(host, state['inviteQr'])[1].startswith(b'\x89PNG\r\n\x1a\n')
                assert call(guest, state['inviteQr'])[0] == 404
                assert call(guest, '/api/catalog')[0] == 401
                token = call(guest, '/api/join', {'invite': invite})[1]['token']
                mobile_order = {'requestId': 'mobile-test', 'instance': state['instance'], 'songId': 'v7'}
                assert call(guest, '/api/queue/add', mobile_order, token)[0] == 403
                added = call(remote, '/api/queue/add', mobile_order, remote_token)
                assert added[0] == 201
                removal = {'turnId': added[1]['turn']['id']}
                assert call(guest, '/api/queue/remove', removal, token)[0] == 403
                assert call(remote, '/api/queue/remove', removal, remote_token)[1]['code'] == 'discarded'
                navigation = {'action': 'lobby', 'instance': state['instance']}
                assert call(guest, '/api/session/navigate', navigation, token)[0] == 403
                assert call(remote, '/api/session/navigate', navigation, token)[0] == 401
                assert call(remote, '/api/session/navigate', navigation, remote_token, Origin=guest)[0] == 403
                assert call(guest, '/api/catalog', token=token)[1]['pageSize'] == 20
                assert call(guest, '/api/catalog?offset=5&pageSize=5', token=token)[1]['pageSize'] == 5
                assert len(call(guest, '/api/catalog?offset=5&pageSize=5', token=token)[1]['songs']) == 3
                assert call(guest, '/api/catalog?q=sanchez&format=duo&decade=1990s&language=espanol',
                            token=token)[1]['total'] == 4
                for invalid in ('q=%FF', 'pageSize=0', 'pageSize=101', 'pageSize=abc', 'pageSize=5&pageSize=10'):
                    assert call(guest, '/api/catalog?' + invalid, token=token)[0] == 400
                assert call(guest, '/api/suggestions')[0] == 403
                assert call(guest, '/api/suggestions', {'title': 'cancion nueva', 'artist': 'BEYONCE'}, token)[0] == 201
                updated = call(host, '/api/suggestions')[1]['suggestions'][0]
                assert updated['id'] == before['id'] and updated['votes'] == 2
                assert call(host, '/api/suggestions/review', {'id': updated['id'], 'state': 'shortlisted'})[0] == 200
                a = {'instance': state['instance'], 'requestId': 'one', 'songId': 'v0'}
                b = dict(a, requestId='two', songId='v1')
                assert call(guest, '/api/start', a, token)[0] == 403
                created, result = call(guest, '/api/queue', a, token)
                assert created == 201
                turn = {'turnId': result['turn']['id']}
                assert call(guest, '/api/queue', a, token) == (200, result)
                second_token = call(guest, '/api/join', {'invite': invite})[1]['token']
                assert call(guest, '/api/queue', a, second_token)[1]['code'] == 'already-queued'
                created, second = call(guest, '/api/queue', b, second_token)
                assert created == 201
                assert call(host, '/api/queue/start', {'turnId': second['turn']['id']})[1]['code'] == 'not-head'
                assert call(host, '/api/autoplay', {'enabled': True})[0] == 200
                assert call(host, '/api/queue/start', turn) == (503, {'code': 'start-unconfirmed'})
                assert call(host, '/api/queue/start', turn)[1]['runId'] == 1
                assert len(wire.starts) == 1
                wire.state = 'results 0 - 0 1 natural'
                def status():
                    return call(host, '/api/status')[1]
                state = wait_until(status, lambda state: len(state['queue']) == 1)
                assert state['autoplay']['seconds'] is None
                wire.state = 'lobby 0 - 0 1 natural'
                wait_until(status, lambda state: state['autoplay']['seconds'] == 15)
                state = wait_until(status, lambda state: state['queue'][0]['phase'] == 'playing', timeout=18)
                assert state['queue'][0]['runId'] == 2
                wire.state = 'lobby 0 - 0 2 natural'
                wait_until(status, lambda state: not state['queue'])
                assert len(wire.starts) == 2
            with web(binary, profile, None) as host:
                assert call(host, '/api/suggestions')[1]['suggestions'][0]['state'] == 'shortlisted'
                assert call(host, '/api/status')[1]['last']['runId'] == 2
            with web(binary, profile, address) as host:
                host_state = call(host, '/api/status')[1]
                guest, invite = host_state['inviteUrl'].split('/#')
                token = call(guest, '/api/join', {'invite': invite})[1]['token']
                second_token = call(guest, '/api/join', {'invite': invite})[1]['token']
                a = {'instance': host_state['instance'], 'requestId': 'skip-first', 'songId': 'v0'}
                b = dict(a, requestId='skip-next', songId='v1')
                first = call(guest, '/api/queue', a, token)[1]['turn']['id']
                second = call(guest, '/api/queue', b, second_token)[1]['turn']['id']
                run = call(host, '/api/queue/start', {'turnId': first})[1]['runId']
                wire.state = f'playing {run} v0 500 2 natural'
                order = {'runId': run, 'instance': host_state['instance'], 'action': 'skip'}
                assert call(host, '/api/run/control', dict(order, action='pause'))[1]['code'] == 'paused'
                assert call(host, '/api/run/control', dict(order, action='resume'))[1]['code'] == 'resuming'
                assert call(host, '/api/run/control', dict(order, action='pause'))[1]['code'] == 'paused'
                assert call(host, '/api/run/control', dict(order, action='resume'))[1]['code'] == 'resuming'
                wire.state = f'playing {run} v0 500 2 natural'
                assert call(guest, '/api/run/stop', order, token)[0] == 403
                assert call(host, '/api/run/stop', dict(order, runId=run + 1))[1]['code'] == 'stale-run'
                assert call(host, '/api/run/stop', order)[1]['code'] == 'stopped'
                assert call(host, '/api/run/stop', order)[1]['code'] == 'stopped'
                assert call(host, '/api/run/stop', dict(order, action='cancel'))[1]['code'] == 'stale-run'
                wire.state = f'lobby 0 - 0 {run} skipped'
                state = wait_until(status, lambda state: state['autoplay']['seconds'] == 15)
                assert not state['autoplay']['enabled'] and state['queue'][0]['id'] == second
                assert state['lastTurn']['phase'] == 'skipped'
                state = wait_until(status, lambda state: state['queue'][0]['phase'] == 'playing', timeout=18)
                next_run = state['queue'][0]['runId']
                wire.state = f'playing {next_run} v1 500 {run} skipped'
                assert call(host, '/api/autoplay', {'enabled': True})[0] == 200
                third = call(guest, '/api/queue', dict(a, requestId='cancel-next'), token)[1]['turn']['id']
                assert call(host, '/api/run/stop', dict(order, runId=next_run, action='cancel'))[1]['code'] == 'stopped'
                wire.state = f'lobby 0 - 0 {next_run} cancelled'
                state = wait_until(status, lambda state: state['lastTurn']['phase'] == 'cancelled')
                assert state['autoplay'] == {'enabled': True, 'issue': None, 'next': None, 'seconds': None}
                assert state['queue'][0]['id'] == third and state['queue'][0]['phase'] == 'waiting'

            wire.state = f'lobby 0 - 0 {next_run} natural'
            with web(binary, profile, address) as host:
                before = status()
                assert before['screen'] == 'lobby' and before['queue'] == []
                def lobby_snapshot():
                    path = profile / 'lobby.json'
                    return json.loads(path.read_text()) if path.exists() else {}

                wait_until(lobby_snapshot, lambda snapshot: snapshot.get('queueEmpty') is True)
                guest, invite = before['inviteUrl'].split('/#')
                token = call(guest, '/api/join', {'invite': invite})[1]['token']
                assert call(host, '/api/autoplay', {'enabled': True})[0] == 200
                existing_starts = len(wire.starts)
                order = {'instance': before['instance'], 'requestId': 'late-request', 'songId': 'v2'}
                new_turn = call(guest, '/api/queue', order, token)[1]['turn']['id']
                countdown = wait_until(status, lambda state: state['autoplay']['seconds'] == 3)
                assert countdown['queue'][0]['id'] == new_turn and countdown['active'] is None
                assert len(wire.starts) == existing_starts
                projected = wait_until(lobby_snapshot, lambda snapshot: snapshot.get('countdown', -1) > 0)
                assert projected['queueEmpty'] is False
                assert 1 <= projected['countdown'] <= projected['countdownTotal'] == 3
                assert 0 < projected['countdownMs'] <= 3000
                now_playing = wait_until(status, lambda state: state['queue'][0]['phase'] == 'playing')
                assert now_playing['queue'][0]['id'] == new_turn and len(wire.starts) == existing_starts + 1

            wire.catalog = json.dumps([
                dict(rows[0], id=f'limit-{index}', title=f'Canción {index}')
                for index in range(31)
            ]).encode()
            with web(binary, profile, address) as host:
                initial = status()
                remote, remote_token = initial['hostMobileUrl'].split('/#')
                guest, invite = initial['inviteUrl'].split('/#')
                guest_token = call(guest, '/api/join', {'invite': invite})[1]['token']
                default_page = call(guest, '/api/catalog', token=guest_token)[1]
                assert (default_page['total'], default_page['pageSize'], len(default_page['songs'])) == (31, 20, 20)
                second_page = call(guest, '/api/catalog?offset=20', token=guest_token)[1]
                assert (second_page['pageSize'], len(second_page['songs'])) == (20, 11)
                large_page = call(guest, '/api/catalog?pageSize=50', token=guest_token)[1]
                assert (large_page['pageSize'], len(large_page['songs'])) == (50, 31)
                host_page = call(host, '/api/catalog')[1]
                assert (host_page['pageSize'], len(host_page['songs'])) == (20, 20)
                turns = []
                for index in range(31):
                    order = {'instance': initial['instance'], 'requestId': f'reorder-{index}',
                             'songId': f'limit-{index}'}
                    result, data = call(remote, '/api/queue/add', order, remote_token)
                    if index < 30:
                        assert result == 201
                        turns.append(data['turn']['id'])
                    else:
                        assert (result, data) == (429, {'code': 'queue-limit', 'limit': 30})
                move = {'firstId': turns[1], 'secondId': turns[0]}
                assert call(guest, '/api/queue/reorder', move, guest_token)[0] == 403
                assert call(remote, '/api/queue/reorder', move, guest_token)[0] == 401
                assert call(remote, '/api/queue/reorder', {**move, 'secondId': turns[3]}, remote_token)[0] == 409
                assert call(remote, '/api/autoplay', {'enabled': True}, remote_token)[0] == 200
                assert call(remote, '/api/queue/reorder', move, remote_token)[1]['code'] == 'reordered'
                assert call(remote, '/api/queue/reorder', move, remote_token)[1]['code'] == 'reordered'
                state = status()
                assert [turn['id'] for turn in state['queue']] == [turns[1], turns[0], *turns[2:]]
                assert state['autoplay']['next']['id'] == 'limit-1'

            with web(binary, profile, address) as host:
                initial = status()
                remote, remote_token = initial['hostMobileUrl'].split('/#')
                guest, invite = initial['inviteUrl'].split('/#')
                guest_token = call(guest, '/api/join', {'invite': invite})[1]['token']
                for index in range(4):
                    if index:
                        time.sleep(.36)
                    order = {'instance': initial['instance'], 'requestId': f'guest-cap-{index}',
                             'songId': f'limit-{index}'}
                    assert call(guest, '/api/queue', order, guest_token)[0] == 201
                fast_order = {'instance': initial['instance'], 'requestId': 'guest-fast',
                              'songId': 'limit-4'}
                assert call(guest, '/api/queue', fast_order, guest_token) == (429, {'code': 'slow-down'})
                time.sleep(.36)
                fifth_order = {'instance': initial['instance'], 'requestId': 'guest-cap-4',
                               'songId': 'limit-4'}
                assert call(guest, '/api/queue', fifth_order, guest_token) == (
                    429, {'code': 'guest-queue-limit', 'limit': 4})
                for index in range(20):
                    assert call(guest, '/api/suggestions',
                                {'title': f'Sugerencia {index}', 'artist': 'Prueba'}, guest_token)[0] == 201
                assert call(guest, '/api/suggestions',
                            {'title': 'Sugerencia 20', 'artist': 'Prueba'}, guest_token) == (
                    429, {'code': 'suggestion-limit', 'limit': 20})
                for _ in range(31):
                    assert call(guest, '/api/join', {'invite': invite})[0] == 201
                assert call(guest, '/api/join', {'invite': invite}) == (
                    429, {'code': 'guest-limit', 'limit': 32})
                # Fill the remaining 124 distinct session requests using the host remote.
                for index in range(124):
                    order = {'instance': initial['instance'], 'requestId': f'session-cap-{index}',
                             'songId': f'limit-{4 + (index % 20)}'}
                    code, added = call(remote, '/api/queue/add', order, remote_token)
                    assert code == 201
                    assert call(remote, '/api/queue/remove', {'turnId': added['turn']['id']}, remote_token)[0] == 200
                over_session = {'instance': initial['instance'], 'requestId': 'session-cap-over',
                                'songId': 'limit-25'}
                assert call(remote, '/api/queue/add', over_session, remote_token) == (
                    429, {'code': 'session-request-limit', 'limit': 128})

            library_dir = profile / 'library'
            library_dir.mkdir()
            worker_script = profile / 'mock_song_sources.py'
            source_id = '1' * 32
            song_id = '2' * 32
            worker_script.write_text(
                'import json, sys\n'
                'req = json.loads(sys.argv[4])\n'
                'action = req["action"]\n'
                f'if action == "sources": print(json.dumps({{"sources": [{{"id": "{source_id}", "name": "Demo Repo"}}]}}))\n'
                f'elif action == "search": print(json.dumps({{"total": 1, "results": [{{"id": "{song_id}", "name": "Artista - Tema Demo"}}]}}))\n'
                'elif action == "install": print(json.dumps({"name": "Artista - Tema Demo"}))\n'
                'elif action == "import": print(json.dumps({"name": "Carpeta Local"}))\n'
                'else: print(json.dumps({"code": "invalid-source"}))\n',
                encoding='utf-8',
            )
            with web(binary, profile, address, song_library=library_dir, song_worker=worker_script) as host:
                initial = call(host, '/api/status')[1]
                remote, remote_token = initial['hostMobileUrl'].split('/#')
                guest, invite = initial['inviteUrl'].split('/#')
                guest_token = call(guest, '/api/join', {'invite': invite})[1]['token']
                mobile_html = call(remote, '/')[1].decode('utf-8')
                assert 'id="song-sources"' in mobile_html
                assert 'Añadir canciones a la biblioteca' in mobile_html
                assert call(remote, '/api/song-sources')[0] == 401
                assert call(remote, '/api/song-sources', token=guest_token)[0] == 401
                assert call(guest, '/api/song-sources', token=guest_token)[0] == 403
                listed = call(remote, '/api/song-sources', token=remote_token)
                assert listed == (200, {'sources': [{'id': source_id, 'name': 'Demo Repo'}]})
                search_body = {'action': 'search', 'source': source_id, 'q': 'demo'}
                assert call(remote, '/api/song-sources', search_body, remote_token, Origin=guest)[0] == 403
                searched = call(remote, '/api/song-sources', search_body, remote_token)
                assert searched == (200, {'total': 1, 'results': [{'id': song_id, 'name': 'Artista - Tema Demo'}]})
                installed = call(remote, '/api/song-sources',
                                 {'action': 'install', 'source': source_id, 'song': song_id}, remote_token)
                assert installed == (200, {'name': 'Artista - Tema Demo', 'catalogReloadPending': True})
                remote_status = call(remote, '/api/status', token=remote_token)[1]
                assert remote_status['catalogReloadPending'] is True
                assert 'inviteUrl' not in remote_status and 'hostMobileUrl' not in remote_status
                assert call(remote, '/api/song-sources', {'action': 'reload'}, remote_token) == (
                    202, {'catalogReloadPending': True})
                assert call(remote, '/api/song-sources', {'action': 'import'}, remote_token) == (
                    403, {'code': 'wrong-role'})
                assert call(host, '/api/song-sources', {'action': 'import'}) == (
                    200, {'name': 'Carpeta Local', 'catalogReloadPending': True})


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('binary')
    parser.add_argument('guest_address', help='IPv4 privada activa de esta máquina')
    args = parser.parse_args()
    run(args.binary, args.guest_address)
    print('Axum: catálogo, roles, FIFO, reintento, avance, salto, cancelación, persistencia y cierre verificados.')
