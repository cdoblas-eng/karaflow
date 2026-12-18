# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Start and supervise the local Karaflow session on macOS."""
import argparse
import fcntl
from ipaddress import IPv4Address, IPv4Network
import os
from pathlib import Path
import platform
import re
import select
import signal
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parent
USDX = ROOT / 'UltraStar Deluxe.app/Contents/MacOS/ultrastardx'
LIB = ROOT / 'lib'
WEB = LIB / 'karaflow-web'
SESSION_LOCK = Path.home() / 'Library/Application Support/Karaflow/session.lock'
LAN_NETWORKS = tuple(IPv4Network(value) for value in ('10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16'))
LAUNCHER_COMMAND = re.compile(r'^\S+/(?:Python|python3(?:\.\d+)?) -Bu (/.+?/karaflow\.py)(?: |$)')


def acquire_session_lock(lock):
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return False
    return True


def legacy_session_running():
    listing = subprocess.check_output(['/bin/ps', '-axww', '-o', 'uid=,pid=,command='],
                                      text=True, timeout=3)
    for line in listing.splitlines():
        fields = line.split(maxsplit=2)
        if len(fields) != 3 or fields[0] != str(os.getuid()) or fields[1] == str(os.getpid()):
            continue
        match = LAUNCHER_COMMAND.match(fields[2])
        if not match:
            continue
        launcher = Path(match[1])
        if not (launcher.parent / 'Karaflow.command').is_file():
            continue
        try:
            source = launcher.read_text(encoding='utf-8')
        except OSError:
            continue
        if 'def acquire_session_lock(' not in source:
            return True
    return False


def exit_session(_signal, _frame):
    raise KeyboardInterrupt


def wifi_address():
    result = subprocess.run(['/usr/sbin/ipconfig', 'getifaddr', 'en0'],
                            text=True, capture_output=True, timeout=3)
    try:
        address = IPv4Address(result.stdout.strip())
    except ValueError:
        return None
    return str(address) if any(address in network for network in LAN_NETWORKS) else None


def read_startup(child, label, timeout):
    available, _, _ = select.select([child.stdout], [], [], timeout)
    if not available:
        raise RuntimeError(f'{label} tardó demasiado en arrancar')
    value = child.stdout.readline().strip()
    if not value:
        raise RuntimeError(f'{label} se cerró durante el arranque')
    return value


def wait_for_adapter(child, profile):
    deadline = time.monotonic() + 90
    while time.monotonic() < deadline:
        if child.poll() is not None:
            raise RuntimeError(f'USDX se cerró al arrancar. Consulta {profile / "game.log"}')
        if (profile / 'session').is_file():
            return
        time.sleep(.2)
    raise RuntimeError(f'USDX no abrió su enlace local. Consulta {profile / "game.log"}')


def stop_process(child):
    if child is None or child.poll() is not None:
        return
    try:
        child.send_signal(signal.SIGINT)
        child.wait(timeout=7)
    except subprocess.TimeoutExpired:
        child.terminate()
        try:
            child.wait(timeout=3)
        except subprocess.TimeoutExpired:
            child.kill()
            child.wait()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--songs', type=Path, default=Path.home() / 'Music/UltraStar Deluxe')
    parser.add_argument('--input-device', default='UMC204HD 192k')
    parser.add_argument('--short-fixtures', action='store_true', help='Demo con dos pistas de tres segundos')
    parser.add_argument('--no-browser', action='store_true')
    parser.add_argument('--suggestions-db', type=Path, help='Usar otro archivo de sugerencias en este arranque')
    network = parser.add_mutually_exclusive_group()
    network.add_argument('--host-only', action='store_true')
    network.add_argument('--guest-address', type=IPv4Address)
    args = parser.parse_args()
    version = (ROOT / 'VERSION').read_text(encoding='ascii').strip()
    if platform.system() != 'Darwin' or platform.machine() != 'arm64':
        parser.error('Este paquete está preparado para macOS ARM64')
    if sys.version_info < (3, 9):
        parser.error('Se requiere Python 3.9 o posterior')
    if not USDX.is_file():
        parser.error('Falta el paquete de UltraStar Deluxe')
    if not WEB.is_file():
        parser.error('Falta el servidor Karaflow compilado con Axum')
    if not args.short_fixtures and not args.songs.expanduser().is_dir():
        parser.error(f'No se encontró la biblioteca. Usa --songs para indicar la carpeta: {args.songs}')
    if args.guest_address and not any(args.guest_address in net for net in LAN_NETWORKS):
        parser.error('--guest-address debe ser una IPv4 privada de la LAN')

    signal.signal(signal.SIGTERM, exit_session)
    signal.signal(signal.SIGHUP, exit_session)
    try:
        SESSION_LOCK.parent.mkdir(parents=True, mode=0o700, exist_ok=True)
        with SESSION_LOCK.open('a') as lock:
            if not acquire_session_lock(lock) or legacy_session_running():
                print('Karaflow ya está abierto. Usa el panel de la sesión en curso.', flush=True)
                return 0
            return run_session(args, version, lock.fileno())
    except KeyboardInterrupt:
        return 0
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        print(f'Karaflow: {error}', file=sys.stderr)
        return 1


def run_session(args, version, lock_fd):
    print(f'Karaflow {version} · Mac ARM64', flush=True)
    python = [sys.executable, '-Bu']
    game_args = python + [str(LIB / 'local-control/control.py'), 'launch', str(USDX), '--quiet-ui']
    if args.short_fixtures:
        game_args.append('--short-fixtures')
    else:
        game_args += ['--songs', str(args.songs.expanduser()), '--input-device', args.input_device]

    game = web = None
    try:
        address = None if args.host_only else str(args.guest_address) if args.guest_address else wifi_address()
        game = subprocess.Popen(game_args, stdout=subprocess.PIPE, text=True, start_new_session=True,
                                pass_fds=(lock_fd,))
        profile = Path(read_startup(game, 'USDX', 30))
        print(f'Perfil aislado: {profile}', flush=True)
        wait_for_adapter(game, profile)
        web_args = [str(WEB), str(profile), '--port', '0']
        if args.suggestions_db:
            web_args += ['--suggestions-db', str(args.suggestions_db.expanduser())]
        if address:
            web_args += ['--guest-address', address, '--guest-port', '0', '--remote-host']
        web = subprocess.Popen(web_args, stdout=subprocess.PIPE, text=True, start_new_session=True,
                               pass_fds=(lock_fd,))
        panel = read_startup(web, 'El panel local', 80)
        if not panel.startswith('http://127.0.0.1:'):
            raise RuntimeError('El servidor no devolvió la dirección del panel')
        print(f'Panel del anfitrión: {panel}', flush=True)
        print(f'Invitados en la Wi‑Fi: {address}' if address else 'Sesión solo en este Mac.', flush=True)
        if not args.no_browser:
            subprocess.run(['/usr/bin/open', panel], check=False, timeout=8)

        while game.poll() is None and web.poll() is None:
            time.sleep(.25)
        if game.returncode is not None:
            return game.returncode
        raise RuntimeError('El servidor web se cerró durante la sesión')
    finally:
        try:
            stop_process(web)
        finally:
            stop_process(game)


if __name__ == '__main__':
    raise SystemExit(main())
