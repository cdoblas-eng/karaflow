# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Private, expiring display projection consumed by the isolated USDX lobby."""
import json
import os
from pathlib import Path
from tempfile import NamedTemporaryFile
import time


def atomic_write(path, data):
    temporary = None
    try:
        with NamedTemporaryFile(dir=path.parent, prefix='.lobby-', delete=False) as output:
            temporary = Path(output.name)
            output.write(data)
        os.replace(temporary, path)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


class LobbyPublisher:
    def __init__(self, profile, qr_name, qr_data):
        self.profile = profile
        self.snapshot = profile / 'lobby.json'
        self.image = profile / qr_name.lstrip('/') if qr_name and qr_data else None
        self.qr_data = qr_data
        self.owns = False

    def publish(self, room):
        if not (self.profile / 'session').is_file():
            return
        if not self.owns and self.image:
            atomic_write(self.image, self.qr_data)
        state = room.refresh()
        upcoming = [turn for turn in room.queue if turn.phase in ('waiting', 'starting')][:5]
        last = state.get('last') if state else None
        idle_run = last['runId'] if (last and last['cause'] == 'natural'
                                     and not state['active'] and not room.queue) else 0
        seconds = room.auto_status(False)['seconds']
        data = {
            'countdown': seconds if seconds is not None else -1,
            'until': int(time.time()) + 6,
            'idleRun': idle_run,
            'online': state is not None,
            'queueEmpty': not room.queue,
            'qr': self.image.name if self.image else '',
            'rows': [{key: turn.song.get(key, '')[:240] for key in ('title', 'artist', 'variant')}
                     for turn in upcoming],
        }
        atomic_write(self.snapshot, json.dumps(data, ensure_ascii=False).encode('utf-8'))
        self.owns = True

    def close(self):
        if self.owns:
            self.snapshot.unlink(missing_ok=True)
            if self.image:
                self.image.unlink(missing_ok=True)
