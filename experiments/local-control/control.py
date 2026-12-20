# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""USDX milestone 1: disposable launcher and one local client (Python 3)."""
import argparse
import ctypes
import errno
from hashlib import sha256
import json
import os
from pathlib import Path
import secrets
import shutil
import socket
import subprocess
import tempfile
import time


def fixtures(root, short=False):
    music = root / 'Music/UltraStar Deluxe'
    configure(root, 'System audio recording device', 1)
    for song, hz in [('a', 440), ('b', 660)]:
        path = music / song
        path.mkdir(parents=True)
        tone, tail = (2, 1) if short else (12, 6)
        subprocess.run(['ffmpeg', '-v', 'error', '-f', 'lavfi', '-i',
                        f'sine=frequency={hz}:duration={tone}', '-af', f'apad=pad_dur={tail}',
                        '-c:a', 'libmp3lame', path / f'{song}.mp3'], check=True)
        notes = ['#ARTIST:Karaflow', '#TITLE:Gemelas', f'#MP3:{song}.mp3',
                 '#BPM:120', '#GAP:0']
        if short:
            notes += [': 2 5 9 La ', ': 8 6 9 La ']
        else:
            for i in range(9):
                if i in (4, 8):
                    notes.append(f'- {15+8*i}')
                notes.append(f': {16+8*i} 7 9 La ')
        (path / f'{song}.txt').write_text('\n'.join(notes + ['E', '']))
    disk_microphone(root)


def configure(root, device, channels):
    cfg = root / 'Library/Application Support/UltraStar Deluxe'
    cfg.mkdir(parents=True)
    (cfg / 'config.ini').write_text(f"""[Game]
Players=2
Tabs=Off
Language=Spanish
[Graphics]
FullScreen=Off
Resolution=800x600
[Sound]
AudioVolume=15
BackgroundMusicVolume=0
PreviewVolume=0
SfxVolume=0
[Advanced]
OnSongClick=Sing
SyncTo=Music
[Record]
DeviceName[1]={device}
Channel1[1]=1
Channel2[1]={2 if channels == 2 else 0}
[PlayerColor]
P1=5
P2=1
""", encoding='utf-8')


def disk_microphone(root):
    subprocess.run(['ffmpeg', '-v', 'error', '-f', 'lavfi', '-i',
                    'aevalsrc=0.6*sin(2*PI*440*t):s=44100:d=24',
                    '-f', 's16le', root / 'mic.raw'], check=True)


def clone_songs(source, root):
    source = source.expanduser().resolve(strict=True)
    if not source.is_dir() or source in root.parents:
        raise ValueError('Indica la carpeta de canciones de USDX')
    target = root / 'Music/UltraStar Deluxe'
    target.parent.mkdir()
    # APFS duplicates the library without copying media blocks on this Mac.
    clone = ctypes.CDLL(None, use_errno=True).clonefile
    clone.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_int]
    if clone(os.fsencode(source), os.fsencode(target), 0):
        error = ctypes.get_errno()
        if error not in (errno.ENOTSUP, errno.EXDEV):
            raise OSError(error, os.strerror(error), str(source))
        shutil.copytree(source, target, symlinks=True)


def launch(binary, parent, baseline=False, songs=None,
           input_device='UMC204HD 192k', disk_audio=False, short_fixtures=False, debug=True):
    root = Path(tempfile.mkdtemp(prefix='usdx-', dir=parent)).resolve()
    print(root, flush=True)
    env = dict(os.environ, HOME=str(root))
    for key in ('KARAFLOW_FD', 'KARAFLOW_TOKEN', 'KARAFLOW_CATALOG', 'KARAFLOW_LOBBY_DIR',
                'SDL_AUDIO_DISK_INPUT_FILE', 'SDL_AUDIO_DISK_OUTPUT_FILE', 'SDL_AUDIO_CHANNELS'):
        env.pop(key, None)
    if songs:
        clone_songs(songs, root)
        configure(root, 'System audio recording device' if disk_audio else input_device,
                  1 if disk_audio else 2)
        if disk_audio:
            disk_microphone(root)
        env['KARAFLOW_CATALOG'] = '1'
    else:
        fixtures(root, short_fixtures)
    if disk_audio or not songs:
        env.update(SDL_AUDIODRIVER='disk', SDL_AUDIO_DRIVER='disk',
                   SDL_AUDIO_DISK_INPUT_FILE=str(root / 'mic.raw'),
                   SDL_AUDIO_DISK_OUTPUT_FILE=str(root / 'output.raw'))
    else:
        env.update(SDL_AUDIODRIVER='coreaudio', SDL_AUDIO_DRIVER='coreaudio')
    session = root / 'session'
    with socket.socket() as listener, (root / 'game.log').open('wb') as log:
        fds = ()
        if not baseline:
            listener.bind(('127.0.0.1', 0))
            listener.listen(1)
            token = secrets.token_hex(32)
            fds = (listener.fileno(),)
            env.update(KARAFLOW_FD=str(fds[0]), KARAFLOW_TOKEN=token,
                       KARAFLOW_LOBBY_DIR=str(root))
        executable = [str(binary.resolve())] + (['-debug'] if debug else [])
        game = subprocess.Popen(executable, env=env, cwd=root,
                                pass_fds=fds, stdout=log, stderr=subprocess.STDOUT)
        if not baseline:
            with os.fdopen(os.open(session, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600), 'w') as f:
                json.dump([listener.getsockname()[1], token], f)
    try:
        return game.wait()
    except KeyboardInterrupt:
        if game.poll() is None:
            game.terminate()
            try:
                game.wait(timeout=4)
            except subprocess.TimeoutExpired:
                game.kill()
                game.wait()
        return 130
    finally:
        session.unlink(missing_ok=True)


class Client:
    def __init__(self, root):
        port, token = json.loads((root / 'session').read_text())
        if (type(port) is not int or not 1 <= port <= 65535
                or not isinstance(token, str) or len(token) != 64
                or any(c not in '0123456789abcdef' for c in token)):
            raise ValueError('Datos de sesión inválidos')
        self.instance = sha256(('karaflow-usdx-instance:' + token).encode('ascii')).hexdigest()[:32]
        self.sock = socket.create_connection(('127.0.0.1', port), timeout=5)
        self.stream = self.sock.makefile('rb')
        self.events = []
        try:
            self.send('auth ' + token)
            if self.read() != ['ok', '1']:
                raise RuntimeError('Autenticación fallida')
        except BaseException:
            self.close()
            raise

    def close(self):
        self.stream.close()
        self.sock.close()

    def send(self, line):
        if '\n' in line or len(line) > 160:
            raise ValueError('Orden inválida')
        self.sock.sendall((line + '\n').encode('ascii'))

    def catalog(self, revision):
        reply = self.request('catalog ' + revision)
        if len(reply) != 3 or reply[:2] != ['catalog', revision]:
            raise RuntimeError('El catálogo cambió durante la consulta')
        size = int(reply[2])
        if not 2 <= size <= 8 * 1024 * 1024:
            raise ValueError('Tamaño de catálogo no válido')
        payload = self.stream.read(size)
        if len(payload) != size:
            raise ConnectionError('Catálogo incompleto')
        return json.loads(payload.decode('utf-8'))

    def read(self):
        data = self.stream.readline(512)
        if not data.endswith(b'\n'):
            raise ConnectionError('Conexión cerrada o respuesta inválida')
        parts = data.decode('ascii').split()
        if not parts:
            raise ConnectionError('Respuesta vacía')
        if parts[0] == 'ended':
            self.events.append(parts)
        return parts

    def request(self, line):
        self.send(line)
        while True:
            result = self.read()
            if result[0] != 'ended':
                return result


def report(parts):
    print(time.monotonic_ns() // 1_000_000, *parts, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['launch', 'baseline', 'status', 'start', 'watch'])
    parser.add_argument('path', type=Path, help='Ejecutable para lanzar, directorio de sesión para conectar')
    parser.add_argument('args', nargs='*')
    parser.add_argument('--songs', type=Path, help='Carpeta de canciones que se clonará al perfil aislado')
    parser.add_argument('--input-device', default='UMC204HD 192k', help='Nombre de entrada para el catálogo real')
    parser.add_argument('--disk-audio', action='store_true', help='Usar audio sintético con el catálogo real')
    parser.add_argument('--short-fixtures', action='store_true',
                        help='Usar dos pistas de tres segundos para pruebas rápidas')
    parser.add_argument('--quiet-ui', action='store_true', help='Ocultar los indicadores de depuración de USDX')
    opts = parser.parse_args()
    if opts.short_fixtures and (opts.action not in ('launch', 'baseline') or opts.songs):
        parser.error('--short-fixtures requiere una sesión con catálogo sintético')
    if opts.action in ('launch', 'baseline'):
        if opts.songs and opts.action != 'launch':
            parser.error('--songs requiere launch')
        if any(c in opts.input_device for c in '\r\n'):
            parser.error('nombre de entrada inválido')
        return launch(opts.path, '/private/tmp', opts.action == 'baseline',
                      opts.songs, opts.input_device, opts.disk_audio, opts.short_fixtures, not opts.quiet_ui)
    if len(opts.args) != (2 if opts.action == 'start' else 0):
        parser.error('start requiere requestId songId')
    client = Client(opts.path)
    try:
        if opts.action == 'start':
            result = client.request('start ' + ' '.join(opts.args))
            report(result)
            if result[0] != 'accepted':
                return 1
        while True:
            state = client.request('status')
            for event in client.events:
                report(event)
            report(state)
            if opts.action == 'status' or client.events or (
                    opts.action == 'start' and int(state[5]) >= int(result[1])):
                break
            time.sleep(0.25)
    finally:
        client.close()


if __name__ == '__main__':
    raise SystemExit(main())
