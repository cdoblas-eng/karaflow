# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Inspect synthetic SDL disk output in 100 ms blocks, without retaining samples."""
from array import array
from itertools import groupby
from pathlib import Path
import sys


def tones(path):
    with path.open('rb') as stream:
        while True:
            block = stream.read(4410 * 4)
            if len(block) != 4410 * 4:
                return
            samples = array('h', block)[::2]
            if max(samples) < 25:
                yield 0
                continue
            hz = 10 * sum(x <= 0 < y for x, y in zip(samples, samples[1:]))
            yield next((f for f in (440, 660) if abs(hz - f) <= 10), -1)


offset = 0
for freq, group in groupby(tones(Path(sys.argv[1]) / 'output.raw')):
    count = sum(1 for _ in group)
    if freq:
        print(f'{offset/10:.1f}s {freq} Hz {count/10:.1f}s')
    offset += count
