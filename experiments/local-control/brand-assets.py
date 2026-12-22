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


PLUS_JAKARTA_FONT = """[Font_PlusJakartaSans]
Name=Plus Jakarta Sans
RegularFile=PlusJakartaSans/PlusJakartaSans-Regular.ttf
RegularFallbackFile1=NotoSans/GoNotoKurrent-Regular.ttf
RegularFallbackFile2=NotoSans/GoNotoCurrent-Regular.ttf

BoldFile=PlusJakartaSans/PlusJakartaSans-Bold.ttf
BoldFallbackFile1=NotoSans/GoNotoKurrent-Bold.ttf
BoldFallbackFile2=NotoSans/GoNotoCurrent-Bold.ttf

OutlineFile=PlusJakartaSans/PlusJakartaSans-Bold.ttf
OutlineOutline=0.06
OutlineFallbackFile1=NotoSans/GoNotoKurrent-Bold.ttf
OutlineFallbackFile2=NotoSans/GoNotoCurrent-Bold.ttf
BoldHighResFile=PlusJakartaSans/PlusJakartaSans-Bold.ttf
BoldHighResMaxResolution=256
BoldHighResPreCache=0
BoldHighResOutline=0.02

"""


def install_fonts(game):
    src_dir = Path(__file__).with_name('art') / 'fonts' / 'PlusJakartaSans'
    dst_dir = game / 'fonts' / 'PlusJakartaSans'
    dst_dir.mkdir(parents=True, exist_ok=True)
    for ttf in src_dir.glob('*.ttf'):
        shutil.copyfile(ttf, dst_dir / ttf.name)
    fonts_ini = game / 'fonts' / 'fonts.ini'
    text = fonts_ini.read_text(encoding='utf-8')
    if '[Font_PlusJakartaSans]' not in text:
        marker = '[Font_NotoSans]'
        if marker not in text:
            raise RuntimeError('Unexpected fonts.ini layout: missing [Font_NotoSans]')
        fonts_ini.write_text(text.replace(marker, PLUS_JAKARTA_FONT + marker, 1), encoding='utf-8')


def theme_modern(game):
    modern = game / 'themes' / 'Modern.ini'
    text = modern.read_text(encoding='utf-8')
    replacements = [
        (
            'LightBlue = 119 187 210\nDarkBlue = 28 126 171',
            'LightBlue = 232 112 12\nDarkBlue = 28 52 72\nSolarCyan = 31 212 255',
        ),
        (
            'Turkis = 13 186 167',
            'Turkis = 31 212 255',
        ),
        (
            '[CheckPopupStatic1]\n'
            'Tex = interface_dialog_background\n'
            'X = 200\n'
            'Y = 150\n'
            'W = 400\n'
            'H = 200\n'
            'Z = 1\n'
            'Color = White\n'
            'Type = Transparent\n'
            'Reflection = 1\n'
            'ReflectionSpacing = 15',
            '[CheckPopupStatic1]\n'
            'Tex = interface_dialog_background\n'
            'X = 200\n'
            'Y = 150\n'
            'W = 400\n'
            'H = 200\n'
            'Z = 1\n'
            'Color = White\n'
            'Type = Transparent\n'
            'Reflection = 0',
        ),
        (
            '[CheckPopupText1]\n'
            'X = 400\n'
            'Y = 160\n'
            'W = 400\n'
            'Color = ColorLight',
            '[CheckPopupText1]\n'
            'X = 400\n'
            'Y = 160\n'
            'W = 400\n'
            'Color = SolarCyan',
        ),
    ]
    for old, new in replacements:
        if old not in text:
            raise RuntimeError(f'Unexpected Modern.ini block: {old[:40]!r}')
        text = text.replace(old, new, 1)
    modern.write_text(text, encoding='utf-8')


def apply(game):
    for language in (game / 'languages').glob('*.ini'):
        original = language.read_bytes()
        updated = ASSIGNMENT.sub(brand_value, original)
        if language.name == 'Spanish.ini':
            updated = re.sub(rb'(?m)^([ \t]*SING_OPTIONS_JUKEBOX(?:_DESC)?=)Jukebox\b', rb'\1Reproductor', updated)
        if updated != original:
            language.write_bytes(updated)
    brand = Path(__file__).with_name('art') / 'brand'
    for asset in ('ultrastardx-icon.png', 'karaflow-home-bg.jpg', 'karaflow-home-mark.png'):
        shutil.copyfile(brand / asset, game / 'resources/icons' / asset)
    install_fonts(game)
    theme_modern(game)


if __name__ == '__main__':
    apply(Path(sys.argv[1]))
