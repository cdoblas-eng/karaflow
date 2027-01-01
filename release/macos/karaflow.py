# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Start and supervise the local Karaflow session on macOS."""
import argparse
import fcntl
import json
from ipaddress import IPv4Address, IPv4Network
import os
from pathlib import Path
import platform
import re
import select
import signal
import socket
import subprocess
import sys
import time

LIB = Path(__file__).resolve().parent
HELPERS = LIB.parent / 'Helpers'
USDX = HELPERS / 'KaraFlow.app/Contents/MacOS/ultrastardx'
WEB = HELPERS / 'karaflow-web'
GUEST_RELAY_PORT = 18766
HOST_RELAY_PORT = 18767
PUBLIC_HTTPS_PORT = 443
PUBLIC_CHECK_TIMEOUT = 4
RELAY_STARTUP_TIMEOUT = 10
SESSION_LOCK = Path.home() / 'Library/Application Support/Karaflow/session.lock'
RELAY_CONFIG = SESSION_LOCK.parent / 'relay/config.json'
SSH_TARGET = re.compile(r'[A-Za-z0-9._-]+@[A-Za-z0-9][A-Za-z0-9.-]*')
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


def load_saved_relay(args):
    if (args.host_only or args.guest_address or args.public_guest_host or args.relay_ssh
            or args.relay_key or args.public_host_remote or args.short_fixtures):
        return
    key = RELAY_CONFIG.with_name('identity')
    try:
        config = json.loads(RELAY_CONFIG.read_text(encoding='utf-8'))
        host = config['public_guest_host']
        ssh = config['relay_ssh']
        remote = config.get('public_host_remote', False)
        if not isinstance(host, str) or len(host) > 253 or '.' not in host or any(
                not re.fullmatch(r'[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?', label)
                for label in host.split('.')):
            raise ValueError('nombre HTTPS inválido')
        if not isinstance(ssh, str) or not SSH_TARGET.fullmatch(ssh):
            raise ValueError('destino SSH inválido')
        if not isinstance(remote, bool) or not key.is_file():
            raise ValueError('mando o clave SSH sin configurar')
    except FileNotFoundError:
        return
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f'Aviso: configuración del túnel inválida ({error}). Usando red local.', file=sys.stderr)
        return
    args.public_guest_host = host
    args.relay_ssh = ssh
    args.relay_key = key
    args.public_host_remote = remote


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--songs', type=Path, default=Path.home() / 'Music/UltraStar Deluxe')
    parser.add_argument('--input-device', default='UMC204HD 192k')
    parser.add_argument('--short-fixtures', action='store_true', help='Demo con dos pistas de tres segundos')
    parser.add_argument('--no-browser', action='store_true', help='Abrir el panel solo desde Menú anfitrión')
    parser.add_argument('--suggestions-db', type=Path, help='Usar otro archivo de sugerencias en este arranque')
    parser.add_argument('--song-repository', action='append', default=[],
                        metavar='PROPIETARIO/REPOSITORIO[@RAMA]',
                        help='Añadir un repositorio público de GitHub al panel de canciones')
    network = parser.add_mutually_exclusive_group()
    network.add_argument('--host-only', action='store_true')
    network.add_argument('--guest-address', type=IPv4Address)
    network.add_argument('--public-guest-host', help='Nombre HTTPS del acceso público para invitados')
    parser.add_argument('--relay-ssh', help='Usuario y host SSH del túnel inverso')
    parser.add_argument('--relay-key', type=Path, help='Clave SSH dedicada del túnel inverso')
    parser.add_argument('--public-host-remote', action='store_true',
                        help='Habilitar el mando privado del anfitrión por HTTPS')
    args = parser.parse_args()
    load_saved_relay(args)
    version = (LIB / 'VERSION').read_text(encoding='ascii').strip()
    if platform.system() != 'Darwin' or platform.machine() != 'arm64':
        parser.error('Este paquete está preparado para macOS ARM64')
    if sys.version_info < (3, 9):
        parser.error('Se requiere Python 3.9 o posterior')
    if not USDX.is_file():
        parser.error('Falta el paquete de KaraFlow')
    if not WEB.is_file():
        parser.error('Falta el servidor Karaflow compilado con Axum')
    if not args.short_fixtures and not args.songs.expanduser().is_dir():
        parser.error(f'No se encontró la biblioteca. Usa --songs para indicar la carpeta: {args.songs}')
    if args.guest_address and not any(args.guest_address in net for net in LAN_NETWORKS):
        parser.error('--guest-address debe ser una IPv4 privada de la LAN')
    if args.public_guest_host:
        if not args.relay_ssh or not args.relay_key:
            parser.error('--public-guest-host requiere --relay-ssh y --relay-key')
        if not SSH_TARGET.fullmatch(args.relay_ssh):
            parser.error('--relay-ssh debe tener el formato usuario@host')
        args.relay_key = args.relay_key.expanduser().resolve()
        if not args.relay_key.is_file():
            parser.error('No se encontró la clave dedicada del túnel')
    elif args.relay_ssh or args.relay_key:
        parser.error('Los parámetros del túnel requieren --public-guest-host')
    if args.public_host_remote and not args.public_guest_host:
        parser.error('--public-host-remote requiere --public-guest-host')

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

    game = web = relay = None
    try:
        address = None
        public_mode = False
        if not (args.host_only or args.public_guest_host):
            address = str(args.guest_address) if args.guest_address else wifi_address()
        game = subprocess.Popen(game_args, stdout=subprocess.PIPE, text=True, start_new_session=True,
                                pass_fds=(lock_fd,))
        profile = Path(read_startup(game, 'USDX', 30))
        print(f'Perfil aislado: {profile}', flush=True)
        wait_for_adapter(game, profile)
        if args.public_guest_host:
            relay, fallback_reason = establish_guest_relay(args, profile, game)
            if relay is not None:
                public_mode = True
            else:
                address = wifi_address()
                print(
                    f'Aviso: no se pudo conectar con https://{args.public_guest_host} '
                    f'({fallback_reason}). Cambiando automáticamente a modo red local.',
                    flush=True,
                )
        web_args = [str(WEB), str(profile), '--port', '0']
        if not args.short_fixtures:
            web_args += ['--song-library', str(args.songs.expanduser().resolve(strict=True)),
                         '--song-worker', str(LIB / 'song_sources.py'), '--song-python', sys.executable]
            for repository in args.song_repository:
                web_args += ['--song-repository', repository]
        if args.suggestions_db:
            web_args += ['--suggestions-db', str(args.suggestions_db.expanduser())]
        if address:
            web_args += ['--guest-address', address, '--guest-port', '0', '--remote-host']
        if public_mode:
            web_args += ['--public-guest-host', args.public_guest_host,
                         '--guest-port', str(GUEST_RELAY_PORT)]
            if args.public_host_remote:
                web_args += ['--public-remote-port', str(HOST_RELAY_PORT)]
        web = subprocess.Popen(web_args, stdout=subprocess.PIPE, text=True, start_new_session=True,
                               pass_fds=(lock_fd,))
        panel = read_startup(web, 'El panel local', 80)
        if not panel.startswith('http://127.0.0.1:'):
            raise RuntimeError('El servidor no devolvió la dirección del panel')
        print(f'Panel del anfitrión: {panel}', flush=True)
        if public_mode:
            print(f'Acceso HTTPS de invitados: https://{args.public_guest_host}', flush=True)
        else:
            print(f'Invitados en la Wi‑Fi: {address}' if address else 'Sesión solo en este Mac.', flush=True)
        if not args.no_browser:
            subprocess.run(['/usr/bin/open', panel], check=False, timeout=8)

        panel_request = profile / 'open-host-panel'
        next_relay_attempt = 0
        while game.poll() is None and web.poll() is None:
            if panel_request.exists():
                panel_request.unlink(missing_ok=True)
                try:
                    subprocess.run(['/usr/bin/open', panel], check=True, timeout=8)
                except (OSError, subprocess.SubprocessError) as error:
                    print(f'No se pudo abrir el panel: {error}', file=sys.stderr)
            if (public_mode and (relay is None or relay.poll() is not None)
                    and time.monotonic() >= next_relay_attempt):
                relay = open_guest_relay(args, profile)
                next_relay_attempt = time.monotonic() + 5
            time.sleep(.25)
        if game.returncode is not None:
            return game.returncode
        raise RuntimeError('El servidor web se cerró durante la sesión')
    finally:
        try:
            stop_process(relay)
        finally:
            try:
                stop_process(web)
            finally:
                stop_process(game)


def relay_ports(args):
    return [GUEST_RELAY_PORT, HOST_RELAY_PORT] if args.public_host_remote else [GUEST_RELAY_PORT]


def check_public_host(host, port=PUBLIC_HTTPS_PORT, timeout=PUBLIC_CHECK_TIMEOUT):
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return None
    except OSError as error:
        return str(error)


def ssh_control_path(path):
    return str(path).replace('%', '%%')


def establish_guest_relay(args, profile, game):
    https_error = check_public_host(args.public_guest_host)
    if https_error is not None:
        return None, f'HTTPS no accesible: {https_error}'

    control = profile / 'relay.sock'
    try:
        control.unlink()
    except FileNotFoundError:
        pass

    relay = open_guest_relay(args, profile, control=control, forward=False)
    ctl_arg = ssh_control_path(control)
    deadline = time.monotonic() + RELAY_STARTUP_TIMEOUT
    connected = False
    try:
        while time.monotonic() < deadline:
            if game.poll() is not None:
                raise RuntimeError(f'USDX se cerró al arrancar. Consulta {profile / "game.log"}')
            if relay.poll() is not None:
                return None, f'túnel SSH cerrado con código {relay.returncode}'
            if control.exists():
                try:
                    check = subprocess.run(
                        ['/usr/bin/ssh', '-o', 'ControlMaster=no', '-S', ctl_arg, '-O', 'check',
                         args.relay_ssh],
                        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL, timeout=3,
                    )
                except subprocess.TimeoutExpired:
                    stop_process(relay)
                    return None, 'tiempo de espera agotado al comprobar el túnel SSH'
                if check.returncode == 0:
                    connected = True
                    break
            time.sleep(.1)
        if not connected:
            stop_process(relay)
            return None, 'tiempo de espera agotado al abrir el túnel SSH'

        forward_cmd = ['/usr/bin/ssh', '-o', 'ControlMaster=no', '-S', ctl_arg, '-O', 'forward']
        for port in relay_ports(args):
            endpoint = f'127.0.0.1:{port}'
            forward_cmd += ['-R', f'{endpoint}:{endpoint}']
        forward_cmd.append(args.relay_ssh)
        with (profile / 'guest-relay.log').open('ab') as log:
            try:
                forwarded = subprocess.run(
                    forward_cmd, stdin=subprocess.DEVNULL, stdout=log, stderr=log, timeout=8,
                )
            except subprocess.TimeoutExpired:
                stop_process(relay)
                return None, 'tiempo de espera agotado al activar los puertos remotos'
        if forwarded.returncode != 0 or relay.poll() is not None:
            stop_process(relay)
            return None, 'no se pudieron abrir los puertos remotos en el servidor'
        return relay, None
    except BaseException:
        stop_process(relay)
        raise
    finally:
        if relay.poll() is not None:
            try:
                control.unlink()
            except OSError:
                pass


def open_guest_relay(args, profile, control=None, forward=True):
    command = ['/usr/bin/ssh', '-NT', '-i', str(args.relay_key),
               '-o', 'IdentitiesOnly=yes', '-o', 'BatchMode=yes',
               '-o', 'StrictHostKeyChecking=yes', '-o', 'ConnectTimeout=8',
               '-o', 'ExitOnForwardFailure=yes', '-o', 'ServerAliveInterval=20',
               '-o', 'ServerAliveCountMax=3']
    if control is not None:
        command += ['-o', 'ControlMaster=yes', '-o', f'ControlPath={ssh_control_path(control)}',
                    '-o', 'ControlPersist=no']
    else:
        command += ['-o', 'ControlMaster=no', '-o', 'ControlPath=none']
    if forward:
        for port in relay_ports(args):
            endpoint = f'127.0.0.1:{port}'
            command += ['-R', f'{endpoint}:{endpoint}']
    command.append(args.relay_ssh)
    with (profile / 'guest-relay.log').open('ab') as log:
        return subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=log, stderr=log,
                                start_new_session=True)


if __name__ == '__main__':
    raise SystemExit(main())
