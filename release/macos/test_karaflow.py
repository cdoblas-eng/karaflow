# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

import argparse
import io
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import karaflow


class FakeProcess:
    def __init__(self, stdout_lines=None, returncode=None, poll_sequence=None):
        self.stdout = io.StringIO(''.join(stdout_lines or []))
        self.returncode = returncode
        self._poll_sequence = list(poll_sequence) if poll_sequence is not None else None
        self.stopped = False

    def poll(self):
        if self._poll_sequence:
            self.returncode = self._poll_sequence.pop(0)
        return self.returncode

    def send_signal(self, _sig):
        self.stopped = True
        if self.returncode is None:
            self.returncode = 0

    def wait(self, timeout=None):
        return self.returncode


def make_args(public=True, remote=True):
    return argparse.Namespace(
        songs=Path('/tmp/songs'),
        input_device='UMC204HD 192k',
        short_fixtures=True,
        no_browser=True,
        suggestions_db=None,
        song_repository=[],
        host_only=False,
        guest_address=None,
        public_guest_host='karaoke.example.test' if public else None,
        relay_ssh='karaflow-relay@contabo' if public else None,
        relay_key=Path('/tmp/relay-key') if public else None,
        public_host_remote=remote if public else False,
    )


class RelayFallbackTest(unittest.TestCase):
    def test_check_public_host_unreachable_skips_ssh(self):
        args = make_args()
        game = FakeProcess()
        with tempfile.TemporaryDirectory() as tmp:
            profile = Path(tmp)
            with mock.patch.object(karaflow, 'check_public_host', return_value='connection refused'), \
                 mock.patch.object(karaflow, 'open_guest_relay') as open_relay:
                relay, reason = karaflow.establish_guest_relay(args, profile, game)
        self.assertIsNone(relay)
        self.assertIn('HTTPS no accesible', reason)
        open_relay.assert_not_called()

    def test_ssh_exit_triggers_fallback(self):
        args = make_args()
        game = FakeProcess()
        failed_ssh = FakeProcess(returncode=255)
        with tempfile.TemporaryDirectory() as tmp:
            profile = Path(tmp)
            with mock.patch.object(karaflow, 'check_public_host', return_value=None), \
                 mock.patch.object(karaflow, 'open_guest_relay', return_value=failed_ssh):
                relay, reason = karaflow.establish_guest_relay(args, profile, game)
        self.assertIsNone(relay)
        self.assertIn('255', reason)

    def test_forward_failure_stops_ssh_and_falls_back(self):
        args = make_args()
        game = FakeProcess()
        live_ssh = FakeProcess(returncode=None)

        def fake_open(_args, profile, control=None, forward=True):
            self.assertFalse(forward)
            self.assertIsNotNone(control)
            control.touch()
            return live_ssh

        def fake_run(cmd, **_kwargs):
            if '-O' in cmd and 'check' in cmd:
                return subprocess.CompletedProcess(cmd, 0)
            if '-O' in cmd and 'forward' in cmd:
                return subprocess.CompletedProcess(cmd, 255)
            raise AssertionError(f'Unexpected command: {cmd}')

        with tempfile.TemporaryDirectory() as tmp:
            profile = Path(tmp)
            with mock.patch.object(karaflow, 'check_public_host', return_value=None), \
                 mock.patch.object(karaflow, 'open_guest_relay', side_effect=fake_open), \
                 mock.patch.object(karaflow.subprocess, 'run', side_effect=fake_run):
                relay, reason = karaflow.establish_guest_relay(args, profile, game)
        self.assertIsNone(relay)
        self.assertTrue(live_ssh.stopped)
        self.assertIn('puertos remotos', reason)

    def test_establish_guest_relay_success_forwards_both_ports(self):
        args = make_args(public=True, remote=True)
        game = FakeProcess()
        live_ssh = FakeProcess(returncode=None)
        forward_commands = []

        def fake_open(_args, _profile, control=None, forward=True):
            self.assertFalse(forward)
            control.touch()
            return live_ssh

        def fake_run(cmd, **_kwargs):
            if 'check' in cmd:
                return subprocess.CompletedProcess(cmd, 0)
            if 'forward' in cmd:
                forward_commands.append(cmd)
                return subprocess.CompletedProcess(cmd, 0)
            raise AssertionError(f'Unexpected command: {cmd}')

        with tempfile.TemporaryDirectory() as tmp:
            profile = Path(tmp)
            with mock.patch.object(karaflow, 'check_public_host', return_value=None), \
                 mock.patch.object(karaflow, 'open_guest_relay', side_effect=fake_open), \
                 mock.patch.object(karaflow.subprocess, 'run', side_effect=fake_run):
                relay, reason = karaflow.establish_guest_relay(args, profile, game)
        self.assertIs(relay, live_ssh)
        self.assertIsNone(reason)
        self.assertEqual(len(forward_commands), 1)
        cmd = forward_commands[0]
        self.assertIn(f'127.0.0.1:{karaflow.GUEST_RELAY_PORT}:127.0.0.1:{karaflow.GUEST_RELAY_PORT}', cmd)
        self.assertIn(f'127.0.0.1:{karaflow.HOST_RELAY_PORT}:127.0.0.1:{karaflow.HOST_RELAY_PORT}', cmd)

    def test_check_public_host_real_loopback_socket(self):
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as server:
            server.bind(('127.0.0.1', 0))
            server.listen(1)
            port = server.getsockname()[1]
            self.assertIsNone(karaflow.check_public_host('127.0.0.1', port=port, timeout=1))
        self.assertIsNotNone(karaflow.check_public_host('127.0.0.1', port=port, timeout=1))

    def _run_session_scenario(self, relay_result, wifi_ip):
        args = make_args(public=True, remote=True)
        spawned = []

        with tempfile.TemporaryDirectory() as tmp:
            profile = Path(tmp)
            (profile / 'session').write_text('ok', encoding='utf-8')
            game = FakeProcess(stdout_lines=[f'{profile}\n'], poll_sequence=[None, 0])
            web = FakeProcess(stdout_lines=['http://127.0.0.1:54321\n'], returncode=None)

            def fake_popen(cmd, **_kwargs):
                spawned.append(cmd)
                return game if len(spawned) == 1 else web

            output = io.StringIO()
            with mock.patch.object(karaflow.subprocess, 'Popen', side_effect=fake_popen), \
                 mock.patch.object(karaflow, 'read_startup', side_effect=[str(profile), 'http://127.0.0.1:54321']), \
                 mock.patch.object(karaflow, 'establish_guest_relay', return_value=relay_result), \
                 mock.patch.object(karaflow, 'open_guest_relay') as reconnect_relay, \
                 mock.patch.object(karaflow, 'wifi_address', return_value=wifi_ip), \
                 mock.patch.object(karaflow.time, 'sleep'), \
                 mock.patch('sys.stdout', output):
                code = karaflow.run_session(args, '0.3.38-dev', 0)
            return code, spawned[1], output.getvalue(), reconnect_relay

    def test_host_panel_opens_only_on_request_and_server_stops_with_game(self):
        args = make_args(public=False, remote=False)
        args.host_only = True
        game = FakeProcess(poll_sequence=[None, None, None, 0])
        web = FakeProcess(returncode=None)
        panel = 'http://127.0.0.1:54321'
        with tempfile.TemporaryDirectory() as tmp:
            request = Path(tmp) / 'open-host-panel'

            def session_ticks():
                browser.assert_not_called()
                request.touch()
                yield
                self.assertTrue(browser.called)
                yield
                yield

            with mock.patch.object(karaflow.subprocess, 'Popen', side_effect=[game, web]), \
                 mock.patch.object(karaflow, 'read_startup', side_effect=[tmp, panel]), \
                 mock.patch.object(karaflow, 'wait_for_adapter'), \
                 mock.patch.object(karaflow.subprocess, 'run') as browser, \
                 mock.patch.object(karaflow.time, 'sleep', side_effect=session_ticks()), \
                 mock.patch('sys.stdout', io.StringIO()):
                self.assertEqual(karaflow.run_session(args, '1.0.0', 0), 0)
            browser.assert_called_once_with(['/usr/bin/open', panel], check=True, timeout=8)
            self.assertFalse(request.exists())
            self.assertTrue(web.stopped)

    def test_run_session_falls_back_to_wifi_when_vps_down(self):
        code, web_cmd, stdout, reconnect_relay = self._run_session_scenario(
            (None, 'HTTPS no accesible: timed out'), '192.168.1.145'
        )
        self.assertEqual(code, 0)
        self.assertIn('--guest-address', web_cmd)
        self.assertIn('192.168.1.145', web_cmd)
        self.assertIn('--remote-host', web_cmd)
        self.assertNotIn('--public-guest-host', web_cmd)
        self.assertNotIn('--public-remote-port', web_cmd)
        self.assertIn('Cambiando automáticamente a modo red local', stdout)
        self.assertIn('Invitados en la Wi‑Fi: 192.168.1.145', stdout)
        reconnect_relay.assert_not_called()

    def test_run_session_falls_back_to_host_only_without_wifi(self):
        code, web_cmd, stdout, reconnect_relay = self._run_session_scenario(
            (None, 'túnel SSH cerrado con código 255'), None
        )
        self.assertEqual(code, 0)
        self.assertNotIn('--guest-address', web_cmd)
        self.assertNotIn('--public-guest-host', web_cmd)
        self.assertIn('Sesión solo en este Mac.', stdout)
        reconnect_relay.assert_not_called()

    def test_run_session_keeps_public_mode_when_vps_up(self):
        live_relay = FakeProcess(returncode=None)
        code, web_cmd, stdout, reconnect_relay = self._run_session_scenario(
            (live_relay, None), '192.168.1.145'
        )
        self.assertEqual(code, 0)
        self.assertIn('--public-guest-host', web_cmd)
        self.assertIn('karaoke.example.test', web_cmd)
        self.assertIn('--public-remote-port', web_cmd)
        self.assertNotIn('--guest-address', web_cmd)
        self.assertIn('Acceso HTTPS de invitados: https://karaoke.example.test', stdout)
        self.assertTrue(live_relay.stopped)
        reconnect_relay.assert_not_called()


if __name__ == '__main__':
    unittest.main()
