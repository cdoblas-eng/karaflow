# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Verify frame ordering and one committed close per run in the test build."""
from pathlib import Path
import sys


def verify(lines):
    traces = [line.split()[1:] for line in lines if line.startswith('race ')]
    expected = [
        ('1', 'before-end', '0', 'cancelled'),
        ('2', 'end-before-input', '1', 'cancelled'),
        ('3', 'after-draw', '1', 'natural'),
    ]
    for run, place, finished, cause in expected:
        (queue,) = [row for row in traces if row[0] == 'queue' and row[2] == run]
        inputs = [row for row in traces if row[0] == 'input' and row[2] == run]
        closes = [row for row in traces if row[0] == 'close' and row[2] == run]
        (winner,) = [row for row in closes if row[4] == '1']
        assert queue[3:5] == [place, finished], queue
        assert winner[3] == cause, closes
        frame = int(queue[1])
        assert int(winner[1]) == frame, (queue, winner)
        if run == '3':
            assert traces.index(winner) < traces.index(queue)
            assert inputs and int(inputs[0][1]) == frame + 1, inputs
        else:
            assert inputs and inputs[0][1:] == [str(frame), run, '0'], inputs
            assert traces.index(queue) < traces.index(inputs[0]) < traces.index(winner)
        print(f'PASS frame={frame} runId={run} cause={cause} closes=1')


if __name__ == '__main__':
    verify((Path(sys.argv[1]) / 'game.log').read_text(errors='replace').splitlines())
