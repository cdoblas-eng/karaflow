# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Generate and launch an isolated USDX audio/video sync fixture."""
import math
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import wave

PULSES = (5, 8, 11, 14, 17, 20, 23, 26)
DURATION = 30
SAMPLE_RATE = 48_000


def make_song(directory):
    directory.mkdir(parents=True)
    # PTS of the leading edge is identical in the video and the PCM file.
    flashes = '+'.join(f'between(n,{second * 60},{second * 60 + 11})'
                       for second in PULSES)
    subprocess.run([
        'ffmpeg', '-v', 'error', '-f', 'lavfi', '-i',
        f'color=0x202020:size=640x360:rate=60:duration={DURATION}',
        '-vf', f"drawbox=color=white:t=fill:enable='{flashes}'",
        '-an', '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
        directory / 'destellos.mp4',
    ], check=True)

    samples = bytearray(DURATION * SAMPLE_RATE * 2)
    for second in PULSES:
        for index in range(SAMPLE_RATE // 10):
            # A short raised edge avoids clicks at the beginning and end.
            envelope = min(1., index / 48, (SAMPLE_RATE // 10 - 1 - index) / 48)
            value = round(8500 * envelope * math.sin(2 * math.pi * 1000 * index / SAMPLE_RATE))
            struct.pack_into('<h', samples, 2 * (second * SAMPLE_RATE + index), value)

    with wave.open(str(directory / 'pitidos.wav'), 'wb') as audio:
        audio.setparams((1, 2, SAMPLE_RATE, 0, 'NONE', 'not compressed'))
        audio.writeframes(samples)

    lines = [
        '#VERSION:1.0.0', '#TITLE:Prueba HDMI', '#ARTIST:Karaflow',
        '#AUDIO:pitidos.wav', '#VIDEO:destellos.mp4', '#VIDEOGAP:0', '#BPM:120',
        '#GAP:0',
    ]
    for second in PULSES:
        lines.extend((f': {second * 8} 2 0 Pulso ', f'- {second * 8 + 4}'))
    (directory / 'hdmi.txt').write_text('\n'.join(lines + ['E', '']), encoding='utf-8')


def main():
    binary = Path(sys.argv[1]).resolve(strict=True)
    root = Path(tempfile.mkdtemp(prefix='karaflow-hdmi-', dir='/private/tmp'))
    print(root, flush=True)
    config = root / 'Library/Application Support/UltraStar Deluxe'
    config.mkdir(parents=True)
    (config / 'config.ini').write_text("""[Game]
Players=1
Tabs=Off
Language=English
[Graphics]
FullScreen=Off
Resolution=800x600
VideoEnabled=On
Oscilloscope=Off
[Sound]
AudioVolume=40
SfxVolume=0
BackgroundMusicVolume=0
PreviewVolume=0
[Advanced]
OnSongClick=Sing
SyncTo=Music
""", encoding='utf-8')
    make_song(root / 'Music/UltraStar Deluxe/HDMI')
    env = dict(os.environ, HOME=str(root), SDL_AUDIODRIVER='coreaudio',
               SDL_AUDIO_DRIVER='coreaudio')
    for key in ('KARAFLOW_FD', 'KARAFLOW_TOKEN', 'SDL_AUDIO_DISK_INPUT_FILE',
                'SDL_AUDIO_DISK_OUTPUT_FILE'):
        env.pop(key, None)
    # A dedicated song and profile keep the test independent of the catalogue.
    with (root / 'game.log').open('wb') as log:
        return subprocess.call([str(binary), '-debug'], env=env, cwd=root,
                               stdout=log, stderr=subprocess.STDOUT)


if __name__ == '__main__':
    raise SystemExit(main())
