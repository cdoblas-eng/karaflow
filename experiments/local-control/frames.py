# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Summarize optional measure.patch output. Percentile by nearest rank."""
from math import ceil
from pathlib import Path
import sys

lines = iter((Path(sys.argv[1]) / 'game.log').read_text(errors='replace').splitlines())
for line in lines:
    if 'frames ' not in line:
        continue
    rate, count = map(int, line.split('frames ', 1)[1].split())
    values = sorted(int(next(lines)) * 1000 / rate for _ in range(count - 1))
    if values:
        print(f'n={len(values)} p95={values[ceil(.95 * len(values))-1]:.3f} ms '
              f'max={values[-1]:.3f} ms')
