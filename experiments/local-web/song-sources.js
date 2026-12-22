// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

'use strict';

const songSources = document.getElementById('song-sources');
const sourceSearch = document.getElementById('song-source-search');
const sourceSelect = document.getElementById('song-source');
const sourceQuery = document.getElementById('song-source-query');
const sourceResults = document.getElementById('song-source-results');
const sourceNotice = document.getElementById('song-source-notice');
const sourceProgress = document.getElementById('song-source-progress');
const sourcePath = '/api/song-sources';
const sourceErrors = {
  'source-busy': 'Ya hay una operación en curso. Espera a que termine.',
  'source-unavailable': 'El repositorio no está disponible. Inténtalo más tarde.',
  'source-timeout': 'El repositorio tardó demasiado en responder. Inténtalo de nuevo.',
  'source-too-large': 'El repositorio es demasiado grande para consultarlo desde KaraFlow.',
  'song-unavailable': 'La canción ya no está en el repositorio. Repite la búsqueda.',
  'already-installed': 'Ya existe una carpeta con ese nombre en la biblioteca.',
  'invalid-package': 'La carpeta debe contener un TXT de UltraStar y el audio que indica el TXT.',
  'package-too-large': 'Este paquete supera el tamaño admitido.',
  'folder-unavailable': 'No se pudo abrir el selector de carpetas del Mac.',
  'import-unavailable': 'No se pudo copiar la canción a la biblioteca.',
};
let sourcePending = false;
let reloadExpected = false;
let reloadSeen = false;
let catalogBeforeAction = null;
let latestSongState = null;

function updateSongSources(state) {
  latestSongState = state;
  if (!reloadExpected || !state) return;
  if (state.catalogReloadPending) {
    reloadSeen = true;
    sourceProgress.textContent = 'Pendiente de recarga. KaraFlow actualizará el catálogo en cuanto pueda hacerlo entre canciones.';
  } else if (reloadSeen || state.catalogRevision !== catalogBeforeAction) {
    reloadExpected = false;
    reloadSeen = false;
    sourceProgress.textContent = 'Catálogo actualizado.';
  }
}

async function songSourceRequest(body, waiting, onSuccess) {
  if (sourcePending) return;
  sourcePending = true;
  sourceNotice.textContent = waiting;
  const revision = latestSongState?.catalogRevision;
  const controls = Array.from(songSources.querySelectorAll('button, input, select'));
  for (const control of controls) control.disabled = true;
  try {
    const response = await fetch(sourcePath, {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify(body),
    });
    const data = await response.json();
    if (!response.ok) {
      sourceNotice.textContent = data.code === 'import-cancelled' ? '' :
        (sourceErrors[data.code] ?? 'No se pudo completar la operación.');
      return;
    }
    sourceNotice.textContent = '';
    if (data.catalogReloadPending) {
      catalogBeforeAction = revision;
      reloadExpected = true;
      reloadSeen = false;
      sourceProgress.textContent = 'Pendiente de recarga del catálogo.';
      updateSongSources(latestSongState);
    }
    onSuccess?.(data);
  } catch {
    sourceNotice.textContent = 'Se perdió la conexión con KaraFlow.';
  } finally {
    sourcePending = false;
    for (const control of controls) control.disabled = false;
  }
}

sourceSelect.addEventListener('change', () => {
  sourceResults.replaceChildren();
  sourceNotice.textContent = '';
});

sourceSearch.addEventListener('submit', event => {
  event.preventDefault();
  const source = sourceSelect.value;
  sourceResults.replaceChildren();
  void songSourceRequest({action: 'search', source, q: sourceQuery.value.trim()}, 'Buscando…', data => {
    sourceNotice.textContent = data.total === 0 ? 'No se encontraron canciones.' :
      data.total > data.results.length ? `Mostrando ${data.results.length} de ${data.total}. Afina la búsqueda para ver el resto.` :
      `${data.total} ${data.total === 1 ? 'canción encontrada' : 'canciones encontradas'}.`;
    for (const song of data.results) {
      const row = document.createElement('li');
      const name = document.createElement('strong');
      const button = document.createElement('button');
      name.textContent = song.name;
      button.type = 'button';
      button.textContent = 'Descargar';
      button.setAttribute('aria-label', 'Descargar ' + song.name);
      button.addEventListener('click', () => {
        void songSourceRequest({action: 'install', source, song: song.id},
          `Descargando ${song.name}…`, () => {
            sourceNotice.textContent = `${song.name} se guardó en la biblioteca.`;
          });
      });
      row.append(name, button);
      sourceResults.append(row);
    }
  });
});

document.getElementById('song-source-import').addEventListener('click', () => {
  void songSourceRequest({action: 'import'}, 'Selecciona la carpeta en el Mac.', data => {
    sourceNotice.textContent = `${data.name} está en la biblioteca.`;
  });
});

document.getElementById('song-source-reload').addEventListener('click', () => {
  void songSourceRequest({action: 'reload'}, 'Solicitando recarga…');
});

void fetch(sourcePath).then(async response => {
  if (response.status === 404) return;
  songSources.hidden = false;
  document.getElementById('open-song-sources').hidden = false;
  if (!response.ok) {
    sourceSearch.hidden = true;
    sourceNotice.textContent = 'No se pudieron cargar los repositorios configurados.';
    return;
  }
  const {sources} = await response.json();
  for (const source of sources) sourceSelect.add(new Option(source.name, source.id));
}).catch(() => {});
