# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Integration checks against a running disposable session. No UI automation."""
import json
from pathlib import Path
import socket
import sys
import time
from control import Client, report

root = Path(sys.argv[1])
case = sys.argv[2]


def assert_reply(command, expected):
    got = client.request(command)
    report(got)
    assert got == expected, (got, expected)


def status():
    state = client.request('status')
    assert len(state) == 9 and state[0] == 'state', state
    return state


if case == 'menu':
    port, _ = json.loads((root / 'session').read_text())
    for bad in (b'status\n', b'auth wrong\n', b'x' * 161):
        with socket.create_connection(('127.0.0.1', port), 2) as sock:
            sock.sendall(bad)
            assert not sock.recv(1)

client = Client(root)
state = status()
report(state)
a, b = state[-2:]
assert a != b and '-' not in (a, b)
if case == 'menu':
    assert_reply('start menu ' + a, ['not-ready', '0'])
    assert_reply('pause', ['invalid', '0'])
    (root / 'previous').write_text(a)
elif case == 'blocked':
    assert_reply('start blocked ' + b, ['not-ready', '0'])
elif case == 'reload':
    old = (root / 'previous').read_text()
    assert state[1] == 'ready' and old not in (a, b)
    assert_reply('start old ' + old, ['invalid-id', '0'])
    assert_reply('start missing unknown', ['invalid-id', '0'])
elif case in ('a', 'b', 'error', 'cancel', 'slow', 'lost', 'race'):
    assert state[1] == 'ready'
    n = str(int(state[5]) + 1)
    song = a if case != 'b' else b
    req = 'start test' + n + ' '
    cmd = req + song
    report(cmd.split())
    accepted = ['accepted', n]
    assert_reply(cmd, accepted)
    assert_reply(cmd, accepted)
    assert_reply(req + (b if song == a else a), ['conflict', '0'])
    if case != 'error':
        assert_reply('start other ' + song, ['busy', '0'])
    if case in ('slow', 'lost'):
        client.sock.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 1024)
        client.sock.setblocking(False)
        try:
            client.sock.sendall(b'status\n' * 100000)
        except BlockingIOError:
            pass
        time.sleep(15 if case == 'lost' else 8)
        client.close()
        client = Client(root)
    deadline = time.monotonic() + 65
    previous = None
    seen = set()
    while time.monotonic() < deadline:
        state = status()
        if state[1] != previous:
            previous = state[1]
            report(state)
        seen.add(state[1])
        if state[5] == n:
            break
        assert state[2:4] == [n, song]
        time.sleep(.1)
    cause = {'error': 'error', 'cancel': 'cancelled', 'lost': 'cancelled'}.get(case, 'natural')
    if case == 'race':
        cause = {'1': 'cancelled', '2': 'cancelled', '3': 'natural'}[n]
    assert state[5:7] == [n, cause], state
    assert ('playing' in seen) == (case not in ('error', 'lost'))
    assert_reply(cmd, accepted)
    for _ in range(10):
        assert status()[5:7] == [n, cause]
    expected = [] if case == 'lost' else [['ended', n, cause]]
    assert client.events == expected, client.events
    for event in client.events:
        report(event)
    client.close()
    client = Client(root)
    assert status()[5:7] == [n, cause] and not client.events
else:
    raise ValueError(case)
client.close()
print('PASS', case)
