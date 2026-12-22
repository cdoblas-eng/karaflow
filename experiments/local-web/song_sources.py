# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Find and install complete UltraStar song folders for the local host panel."""
from collections import defaultdict
import ctypes
import errno
from hashlib import sha256
import json
import math
import os
from pathlib import Path, PurePosixPath
import re
import signal
import subprocess
import sys
import tempfile
import time
import unicodedata
from urllib.parse import quote
from urllib.request import HTTPRedirectHandler, Request, build_opener


OFFICIAL = 'UltraStar-Deluxe/songs@master'
MAX_CHART = 512 * 1024
MAX_PACKAGE = 250 * 1024 * 1024
MAX_INDEX = 16 * 1024 * 1024
AUDIO_EXTENSIONS = {'.mp3', '.ogg', '.opus', '.wav', '.flac', '.m4a', '.aac', '.wma'}
MEDIA_HEADERS = ('COVER', 'BACKGROUND', 'VIDEO', 'INSTRUMENTAL', 'VOCALS')
REPOSITORY = re.compile(r'[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9_.-]{1,100}(?:@[A-Za-z0-9][A-Za-z0-9_./-]{0,99})?')


class Failure(Exception):
    pass


class GitHubOnly(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not newurl.startswith(('https://api.github.com/', 'https://raw.githubusercontent.com/')):
            raise Failure('source-unavailable')
        return super().redirect_request(req, fp, code, msg, headers, newurl)


OPENER = build_opener(GitHubOnly())


def fetch(url, limit, destination=None):
    request = Request(url, headers={'User-Agent': 'KaraFlow song library'})
    with OPENER.open(request, timeout=10) as response:
        if destination is None:
            data = response.read(limit + 1)
            if len(data) > limit:
                raise Failure('package-too-large')
            return data
        left = limit
        with destination.open('xb') as output:
            while chunk := response.read(64 * 1024):
                left -= len(chunk)
                if left < 0:
                    raise Failure('invalid-package')
                output.write(chunk)
        if left:
            raise Failure('invalid-package')


def safe_path(value):
    path = PurePosixPath(value)
    if (path.is_absolute() or not path.parts or '..' in path.parts
            or '\\' in value or ':' in value or any(ord(char) < 32 for char in value)
            or any(part.startswith('.') for part in path.parts)):
        raise Failure('invalid-package')
    return path


def fold(value):
    return ''.join(char for char in unicodedata.normalize('NFKD', value.casefold())
                   if not unicodedata.combining(char))


def key(value):
    return sha256(value.encode('utf-8')).hexdigest()[:32]


def repositories(settings):
    entries = {}
    for spec in (OFFICIAL, *settings):
        if not REPOSITORY.fullmatch(spec):
            raise Failure('invalid-source')
        repo, _, ref = spec.partition('@')
        repo = repo.lower()
        if repo.split('/')[1] in ('.', '..'):
            raise Failure('invalid-source')
        source_id = key(f'{repo}@{ref or "HEAD"}')
        name = 'UltraStar Deluxe · Creative Commons' if spec == OFFICIAL else spec
        entries[source_id] = (name, repo, ref or 'HEAD')
    return entries


def github_catalog(profile, repo, ref):
    cached = profile / ('song-index-' + key(f'{repo}@{ref}') + '.json')
    try:
        if time.time() - cached.stat().st_mtime < 900:
            return json.loads(cached.read_text(encoding='utf-8'))
    except (OSError, ValueError):
        pass
    base = f'https://api.github.com/repos/{repo}'
    details = json.loads(fetch(f'{base}/commits/{quote(ref, safe="")}', MAX_INDEX))
    commit = details['sha']
    tree_id = details['commit']['tree']['sha']
    if not all(re.fullmatch(r'[0-9a-f]{40}', value) for value in (commit, tree_id)):
        raise Failure('source-unavailable')
    tree = json.loads(fetch(f'{base}/git/trees/{tree_id}?recursive=1', MAX_INDEX))
    if tree.get('truncated'):
        raise Failure('source-too-large')
    folders = defaultdict(dict)
    for item in tree['tree']:
        if item['type'] != 'blob' or item.get('mode') not in ('100644', '100755'):
            continue
        try:
            path = safe_path(item['path'])
        except Failure:
            continue
        folders[path.parent.as_posix()][path.name] = item['size']
    catalog = {'commit': commit, 'folders': folders}
    cached.write_text(json.dumps(catalog), encoding='utf-8')
    return catalog


def chart_files(files):
    return sorted(name for name, size in files.items() if name.lower().endswith('.txt')
                  and '/' not in name
                  and not name.lower().startswith(('license', 'licence', 'readme', 'credits'))
                  and 0 < size <= MAX_CHART)


def packages(catalog, repo):
    for folder, files in catalog['folders'].items():
        if chart_files(files) and any(PurePosixPath(name).suffix.lower() in AUDIO_EXTENSIONS
                                      for name in files):
            label = PurePosixPath(folder).name or repo.rsplit('/', 1)[-1]
            yield key(folder), folder, label, files


def headers(data):
    try:
        text = data.decode('utf-8-sig')
    except UnicodeDecodeError:
        text = data.decode('cp1252')
    tags = {}
    lines = text.splitlines()
    for line in lines:
        if line.startswith('#') and ':' in line:
            field, value = line[1:].split(':', 1)
            tags.setdefault(field.upper(), value.strip())
    if not all(tags.get(field) for field in ('TITLE', 'ARTIST', 'BPM')):
        return None
    try:
        bpm = float(tags['BPM'].replace(',', '.'))
    except ValueError:
        raise Failure('invalid-package') from None
    if not math.isfinite(bpm) or bpm <= 0 or not any(
        re.match(r'^[:*FRG]\s+-?\d+\s+\d+\s+-?\d+\s', line) for line in lines
    ):
        raise Failure('invalid-package')
    return tags


def check_audio(path):
    with path.open('rb') as audio:
        prefix = audio.read(16)
    if not (prefix.startswith((b'ID3', b'OggS', b'RIFF', b'RF64', b'fLaC',
                              b'\x30\x26\xb2\x75\x8e\x66\xcf\x11'))
            or prefix[4:8] == b'ftyp'
            or (len(prefix) > 1 and prefix[0] == 0xff and prefix[1] & 0xe0 == 0xe0)):
        raise Failure('invalid-package')


def install(library, label, files, read_chart, copy_file, already_in_library=False):
    real_charts = {}
    required = set()
    audio_files = set()
    for name in chart_files(files):
        data = read_chart(name)
        if len(data) > MAX_CHART:
            raise Failure('invalid-package')
        tags = headers(data)
        if tags is None:
            continue
        version = tags.get('VERSION', '0.3.0')
        if not re.fullmatch(r'\d+\.\d+\.\d+', version):
            raise Failure('invalid-package')
        audio = tags.get('AUDIO') if int(version.split('.', 1)[0]) >= 1 else None
        audio = audio or tags.get('MP3', '')
        media = [safe_path(tags[field]).as_posix() for field in MEDIA_HEADERS if tags.get(field)]
        if (safe_path(audio).as_posix() != audio or PurePosixPath(audio).suffix.lower() not in AUDIO_EXTENSIONS
                or files.get(audio, 0) < 128):
            raise Failure('invalid-package')
        audio_files.add(audio)
        required.update(name for name in media if name in files)
        real_charts[name] = data
    if not real_charts:
        raise Failure('invalid-package')
    if already_in_library:
        return
    destination = library / safe_path(label)
    if os.path.lexists(destination):
        raise Failure('already-installed')
    required.update(audio_files)
    required.update(name for name in files if name.lower().startswith(('license', 'licence', 'credits')))
    if len(required) > 64 or sum(files[name] for name in required) > MAX_PACKAGE:
        raise Failure('package-too-large')
    with tempfile.TemporaryDirectory(prefix='.karaflow-import-', dir=library) as staging:
        content = Path(staging)
        for name in sorted(required):
            target = content / safe_path(name)
            target.parent.mkdir(parents=True, exist_ok=True)
            copy_file(name, target)
            if name in audio_files:
                check_audio(target)
        for name, data in real_charts.items():
            (content / safe_path(name)).write_bytes(data)
        # Keep the existing folder even if it is empty or appears during the download.
        move = ctypes.CDLL(None, use_errno=True).renamex_np
        move.argtypes = (ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint)
        if move(os.fsencode(content), os.fsencode(destination), 0x4):
            error = ctypes.get_errno()
            if error == errno.EEXIST:
                raise Failure('already-installed')
            raise OSError(error, os.strerror(error))


def local_folder(library):
    script = 'POSIX path of (choose folder with prompt "Elige la carpeta de la canción descargada")'
    result = subprocess.run(['/usr/bin/osascript', '-e', script],
                            capture_output=True, text=True, timeout=120)
    if result.returncode:
        raise Failure('import-cancelled' if '(-128)' in result.stderr else 'folder-unavailable')
    source = Path(result.stdout.rstrip('\n')).resolve(strict=True)
    if source == library:
        raise Failure('invalid-package')
    files = {}
    for path in source.rglob('*'):
        if path.is_file() and not path.is_symlink() and not any(
            parent.is_symlink() for parent in path.parents if parent.is_relative_to(source)
        ):
            name = path.relative_to(source).as_posix()
            try:
                safe_path(name)
            except Failure:
                continue
            files[name] = path.stat().st_size
        if len(files) > 512:
            raise Failure('package-too-large')

    def read_chart(name):
        with (source / name).open('rb') as chart:
            return chart.read(MAX_CHART + 1)

    def copy_file(name, target):
        with (source / name).open('rb') as original, target.open('xb') as copy:
            left = files[name]
            while chunk := original.read(64 * 1024):
                left -= len(chunk)
                if left < 0:
                    raise Failure('invalid-package')
                copy.write(chunk)
            if left:
                raise Failure('invalid-package')

    install(library, source.name, files, read_chart, copy_file,
            already_in_library=source.is_relative_to(library))
    return {'name': source.name}


def run(profile, library, settings, request):
    sources = repositories(settings)
    action = request['action']
    if action == 'sources':
        return {'sources': [{'id': ident, 'name': entry[0]} for ident, entry in sources.items()]}
    if action == 'import':
        return local_folder(library)
    if request.get('source') not in sources:
        raise Failure('invalid-source')
    _, repo, ref = sources[request['source']]
    catalog = github_catalog(profile, repo, ref)
    songs = list(packages(catalog, repo))
    if action == 'search':
        terms = fold(request.get('q', '')).split()
        matching = [(ident, title) for ident, _, title, _ in songs
                    if all(term in fold(title) for term in terms)]
        matching.sort(key=lambda result: fold(result[1]))
        return {'total': len(matching), 'results': [{'id': ident, 'name': title}
                                                   for ident, title in matching[:100]]}
    for ident, folder, title, files in songs:
        if ident != request.get('song'):
            continue
        if action == 'lookup':
            artist, separator, song_title = title.partition(' - ')
            if not separator:
                artist, song_title = repo, title
            return {'title': song_title[:80], 'artist': artist[:80]}
        origin = f'https://raw.githubusercontent.com/{repo}/{catalog["commit"]}/'
        prefix = f'{folder}/' if folder != '.' else ''

        def url(name):
            return origin + quote(prefix + name, safe='/')

        install(library, title, files,
                lambda name: fetch(url(name), MAX_CHART),
                lambda name, target: fetch(url(name), files[name], target))
        return {'name': title}
    raise Failure('song-unavailable')


def source_timeout(_signal, _frame):
    raise Failure('source-timeout')


if __name__ == '__main__':
    profile, library = map(Path, sys.argv[1:3])
    settings, request = map(json.loads, sys.argv[3:5])
    try:
        if request['action'] != 'import':
            signal.signal(signal.SIGALRM, source_timeout)
            signal.alarm(90)
        print(json.dumps(run(profile, library, settings, request)))
    except Failure as error:
        print(json.dumps({'code': str(error)}))
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        print(f'KaraFlow song sources: {type(error).__name__}', file=sys.stderr)
        print(json.dumps({'code': 'import-unavailable' if request['action'] == 'import' else 'source-unavailable'}))
