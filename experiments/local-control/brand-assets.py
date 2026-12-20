# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Apply KaraFlow's branding to the assets of a disposable engine checkout."""

from pathlib import Path
import re
import shutil
import sys


# Match the product name in displayed values, leaving translation IDs and URLs intact.
BRAND = re.compile(rb'https?://[^\s]+|\bultrastar(?:[ \t]+deluxe)?\b', re.IGNORECASE)
ASSIGNMENT = re.compile(rb'^([ \t]*[^ \t;#=\[\r\n][^=\r\n]*=)([^\r\n]*)', re.MULTILINE)


def brand_value(match):
    def replace(token):
        return token[0] if token[0].lower().startswith((b'http://', b'https://')) else b'KaraFlow'

    return match[1] + BRAND.sub(replace, match[2])


def apply(game):
    for language in (game / 'languages').glob('*.ini'):
        original = language.read_bytes()
        updated = ASSIGNMENT.sub(brand_value, original)
        if updated != original:
            language.write_bytes(updated)
    icon = Path(__file__).with_name('art') / 'brand' / 'ultrastardx-icon.png'
    shutil.copyfile(icon, game / 'resources/icons/ultrastardx-icon.png')


if __name__ == '__main__':
    apply(Path(sys.argv[1]))
