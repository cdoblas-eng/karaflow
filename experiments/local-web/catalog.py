# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

"""Public song metadata and bounded search on a USDX catalog snapshot."""
from collections import Counter
import re
import unicodedata

PAGE_SIZE = 20
GUEST_PAGE_SIZE = 20
MIN_PAGE_SIZE = 1
MAX_PAGE_SIZE = 100
MAX_QUERY = 96
MAX_FILTER = 120
MISSING = '__missing__'
LANGUAGES = {
    'english': 'Inglés', 'spanish': 'Español', 'espanol': 'Español', 'french': 'Francés',
    'german': 'Alemán', 'portuguese': 'Portugués', 'italian': 'Italiano',
    'japanese': 'Japonés', 'korean': 'Coreano', 'chinese': 'Chino', 'catalan': 'Catalán',
    'galician': 'Gallego', 'basque': 'Euskera',
}
GENRES = {
    'reggaeton': 'Reguetón', 'regueton': 'Reguetón', 'pop rock': 'Pop rock', 'pop/rock': 'Pop rock',
    'banda sonora': 'Banda sonora', 'bandas sonoras': 'Banda sonora', 'soundtrack': 'Banda sonora',
    'villancico': 'Villancicos', 'villancicos': 'Villancicos', 'holiday': 'Villancicos', 'christmas': 'Villancicos',
    'electronica': 'Electrónica', 'electronic': 'Electrónica', 'alternativa': 'Alternativa', 'alternative': 'Alternativa',
    'indie rock': 'Indie', 'latino': 'Latina', 'latin': 'Latina', 'musica latina': 'Latina',
    'pop en espanol': 'Pop', 'rock en espanol': 'Rock', 'urbano latino': 'Urbano',
    'hip-hop/rap': 'Hip hop', 'hip hop': 'Hip hop', 'rap': 'Hip hop',
}
MISSING_LABELS = {
    'language': 'Sin idioma indicado',
    'genre': 'Sin género indicado',
    'decade': 'Sin año indicado',
    'format': 'Sin formato indicado',
}
EMPTY_TAGS = {'', '-', 'unknown', 'desconocido', 'n/a'}
MAX_SONGS = 8192
KEY = re.compile(r'[A-Za-z0-9_-]{1,48}')


def folded(value):
    text = unicodedata.normalize('NFKD', value.casefold())
    return ''.join(char for char in text if not unicodedata.combining(char))


def text_field(row, name):
    value = row.get(name, '')
    if not isinstance(value, str):
        raise ValueError('Metadatos del catálogo inválidos')
    return ' '.join(value.split())[:300]


def tag(value):
    value = value.strip()[:MAX_FILTER]
    return value if folded(value) not in EMPTY_TAGS else ''


def genres_field(value):
    if not tag(value):
        return []
    found = {}
    for part in re.split(r'[/;,]', value):
        name = tag(part)
        if name:
            name = GENRES.get(folded(name), name)
            found.setdefault(folded(name), name)
    return list(found.values())


def project(rows):
    if not isinstance(rows, list) or len(rows) > MAX_SONGS:
        raise ValueError('Catálogo inválido')
    songs = []
    identities = set()
    for row in rows:
        if not isinstance(row, dict):
            raise ValueError('Entrada de catálogo inválida')
        song_id = row.get('id')
        if not isinstance(song_id, str) or not KEY.fullmatch(song_id) or song_id in identities:
            raise ValueError('Identificador de canción inválido')
        identities.add(song_id)
        title, artist = text_field(row, 'title'), text_field(row, 'artist')
        group = (folded(title), folded(artist))
        language = tag(text_field(row, 'language'))
        language = LANGUAGES.get(folded(language), language)
        genres = genres_field(text_field(row, 'genre'))
        details = [text_field(row, 'edition'), 'Dúo' if row.get('duet') is True else 'Solo', language]
        year = row.get('year')
        year_val = year if (type(year) is int and 0 < year <= 9999) else None
        if year_val is not None:
            details.append(str(year_val))
        decade = f'{(year_val // 10) * 10}s' if (year_val is not None and year_val >= 1960) else ('Anteriores' if year_val is not None else '')
        fmt = 'Dúo' if row.get('duet') is True else 'Solo'
        creator = text_field(row, 'creator')
        if creator:
            details.append(creator)
        songs.append((group, {'id': song_id, 'title': title, 'artist': artist,
                              'language': language, 'genres': genres,
                              'decade': decade, 'format': fmt}, details))

    totals = Counter(group for group, _, _ in songs)
    numbers = Counter()
    result = []
    for group, song, details in sorted(songs, key=lambda item: (
            item[0][1], item[0][0], tuple(folded(s) for s in item[2]))):
        numbers[group] += 1
        if totals[group] > 1:
            details.insert(0, f'Versión {numbers[group]} de {totals[group]}')
        song['variant'] = ' · '.join(filter(None, details))
        result.append(song)
    return result


def metadata(song, field):
    if field == 'genre':
        return song.get('genres', [])
    value = song.get(field)
    return [value] if value else []


def facet(catalog, field):
    labels = {}
    counts = Counter()
    for song in catalog:
        values = metadata(song, field)
        if not values:
            counts[MISSING] += 1
        for label in values:
            key = folded(label)
            labels.setdefault(key, label)
            counts[key] += 1
    if field == 'decade':
        ordered = sorted([k for k in labels if k != 'anteriores'], reverse=True)
        if 'anteriores' in labels:
            ordered.append('anteriores')
    else:
        ordered = sorted(labels)
    choices = [{'value': key, 'label': labels[key], 'count': counts[key]} for key in ordered]
    if counts[MISSING]:
        choices.append({'value': MISSING, 'label': MISSING_LABELS[field], 'count': counts[MISSING]})
    return choices


def matches_filter(song, field, selected):
    if not selected:
        return True
    values = metadata(song, field)
    if selected == MISSING:
        return not values
    return any(folded(value) == selected for value in values)


def search(catalog, query, offset, language='', genre='', decade='', format_filter='', *, page_size=PAGE_SIZE):
    tokens = folded(query).split()
    matches = [
        song for song in catalog
        if matches_filter(song, 'language', language)
        and matches_filter(song, 'genre', genre)
        and matches_filter(song, 'decade', decade)
        and matches_filter(song, 'format', format_filter)
        and all(token in folded(song['title'] + ' ' + song['artist']) for token in tokens)
    ] if (tokens or language or genre or decade or format_filter) else catalog
    return {'songs': matches[offset:offset + page_size], 'total': len(matches), 'offset': offset,
            'pageSize': page_size,
            'facets': {field: facet(catalog, field) for field in ('language', 'genre', 'decade', 'format')}}
