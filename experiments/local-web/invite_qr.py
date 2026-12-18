# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Generate the invite PNG locally on macOS, with a manual-link fallback."""
from pathlib import Path
import subprocess

SWIFT = '/usr/bin/swift'
SOURCE = Path(__file__).with_name('invite-qr.swift')
PNG_SIGNATURE = b'\x89PNG\r\n\x1a\n'


def generate(invite_url):
    # Reuse the compiled SDK modules across sessions. The invitation goes over stdin.
    cache = Path.home() / 'Library/Caches/Karaflow/SwiftModules'
    cache.mkdir(parents=True, mode=0o700, exist_ok=True)
    result = subprocess.run(
        [SWIFT, '-module-cache-path', str(cache), str(SOURCE)],
        input=invite_url.encode('utf-8'), capture_output=True, check=True, timeout=60
    )
    if not result.stdout.startswith(PNG_SIGNATURE):
        raise ValueError('El generador no devolvió un PNG')
    return result.stdout
