// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

'use strict';

const notice = document.getElementById('guest-notice');
const catalog = document.getElementById('guest-catalog');
const queue = document.getElementById('guest-queue');
const queueLink = document.getElementById('guest-queue-link');
const libraryLink = document.getElementById('guest-library-link');
const shell = document.querySelector('.guest-shell');
const queuePages = document.getElementById('guest-queue-pages');
const queuePrevious = document.getElementById('guest-queue-previous');
const queueNext = document.getElementById('guest-queue-next');
const queueSummary = document.getElementById('guest-queue-summary');
const filterButton = document.getElementById('guest-filters-button');
const filters = document.getElementById('guest-filters');
const filterSelects = [...filters.querySelectorAll('select')];
const countdown = document.getElementById('guest-countdown');
const empty = document.getElementById('guest-empty');
const retry = document.getElementById('guest-retry');
const suggestionPanel = document.getElementById('guest-suggestions');
const suggestionForm = document.getElementById('suggestion-form');
const suggestionNotice = document.getElementById('suggestion-notice');
const QUEUE_PAGE_SIZE = 5;
const labels = {
  waiting: 'En espera', starting: 'Preparando el turno', playing: 'Turno en curso',
  stale: 'Petición caducada',
};
const errors = {
  'invalid-invite': 'Pide al anfitrión el enlace actual de invitados.',
  'guest-limit': 'La sesión ya alcanzó el límite de invitados.',
  'queue-limit': 'Se ha alcanzado el límite de peticiones.',
  'slow-down': 'Espera un momento antes de hacer otra petición.',
  'already-queued': 'Esta versión ya está en la cola.',
  'invalid-id': 'Esa variante ya no está disponible.',
  'stale-instance': 'KaraFlow se reinició. Vuelve a elegir la canción.',
  'engine-unavailable': 'El juego no está disponible ahora.',
};
let token = sessionStorage.getItem('karaflow-guest');
let pending = null;
let sending = false;
let current = null;
let renderKey;
let queueKey;
let queuePage = 0;
let requestRevision = 0;

const post = (route, body) => fetch(route, {
  method: 'POST',
  headers: {'Content-Type': 'application/json', ...(token ? {Authorization: 'Bearer ' + token} : {})},
  body: JSON.stringify(body),
});

const search = new CatalogSearch(route => fetch(route, {
  headers: {Authorization: 'Bearer ' + token},
}), () => render(current));

function songDetails(song) {
  const info = document.createElement('div');
  const title = document.createElement('strong');
  title.textContent = song.title;
  const artist = document.createElement('span');
  artist.textContent = song.artist;
  const variant = document.createElement('span');
  variant.className = 'song-version';
  variant.textContent = song.variant.split(' · ').filter(part => part.toLowerCase() !== 'unknown').join(' · ');
  info.append(title, artist, variant);
  return info;
}

function render(state) {
  if (state?.instance !== current?.instance) queuePage = 0;
  current = state;
  suggestionPanel.hidden = !token;
  renderCountdown(countdown, state?.autoplay);
  search.update(state);
  const activeFilters = filterSelects.filter(select => select.value).length;
  filterButton.textContent = activeFilters ? `Filtros (${activeFilters})` : 'Filtros';
  const turns = state?.queue ?? [];
  renderQueue(turns);
  const songs = state?.catalogRevision ? search.results : state?.catalog ?? [];
  const key = JSON.stringify([state?.instance, songs, turns, sending, Boolean(pending)]);
  if (key === renderKey) return;
  renderKey = key;
  catalog.replaceChildren();
  const queued = new Map(turns.filter(turn => ['waiting', 'starting', 'playing'].includes(turn.phase))
                               .map(turn => [turn.song.id, turn.phase]));
  for (const song of songs) {
    const row = document.createElement('li');
    const button = document.createElement('button');
    button.type = 'button';
    const phase = queued.get(song.id);
    button.textContent = phase === 'playing' ? 'Sonando' : phase ? 'En cola' : 'Pedir';
    button.setAttribute('aria-label', button.textContent + ' · ' + song.title + ', ' + song.variant);
    button.disabled = Boolean(phase) || sending || Boolean(pending);
    button.addEventListener('click', () => {
      if (phase || sending || pending) return;
      // getRandomValues is available on an HTTP origin on the local network.
      const random = crypto.getRandomValues(new Uint8Array(16));
      const requestId = [...random].map(x => x.toString(16).padStart(2, '0')).join('');
      pending = {instance: state.instance, requestId, songId: song.id};
      void enqueue();
    });
    row.append(songDetails(song), button);
    catalog.append(row);
  }
  retry.hidden = !pending || sending;
}

function renderQueue(turns) {
  const pageCount = Math.ceil(turns.length / QUEUE_PAGE_SIZE);
  queuePage = Math.max(0, Math.min(queuePage, pageCount - 1));
  const start = queuePage * QUEUE_PAGE_SIZE;
  const visible = turns.slice(start, start + QUEUE_PAGE_SIZE);
  const key = JSON.stringify([turns.length, queuePage, visible]);
  if (key === queueKey) return;
  queueKey = key;
  queueLink.textContent = turns.length ? `Cola (${turns.length})` : 'Cola';
  queuePages.hidden = pageCount <= 1;
  queuePrevious.disabled = queuePage === 0;
  queueNext.disabled = queuePage + 1 >= pageCount;
  queueSummary.textContent = pageCount > 1 ? `${start + 1}–${start + visible.length} de ${turns.length} turnos` : '';
  empty.hidden = turns.length > 0;
  queue.replaceChildren();
  queue.start = start + 1;
  for (const turn of visible) {
    const row = document.createElement('li');
    const phase = document.createElement('span');
    phase.className = 'turn-phase';
    phase.dataset.phase = turn.phase;
    phase.textContent = labels[turn.phase];
    row.append(songDetails(turn.song), phase);
    queue.append(row);
  }
}

async function enqueue() {
  if (sending || !pending) return;
  sending = true;
  requestRevision += 1;
  render(current);
  try {
    const response = await post('/api/queue', pending);
    const data = await response.json();
    if (current && data.turn && ['waiting', 'starting', 'playing'].includes(data.turn.phase)
        && !current.queue.some(turn => turn.id === data.turn.id)) {
      current = {...current, queue: [...current.queue, data.turn]};
    }
    if (response.status === 401) {
      sessionStorage.removeItem('karaflow-guest');
      token = null;
      notice.textContent = 'La sesión cambió. Abre el nuevo enlace del anfitrión.';
    } else if (response.ok) {
      notice.textContent = 'Petición añadida a la cola.';
    } else {
      notice.textContent = errors[data.code] ?? 'No se pudo añadir la petición.';
    }
    pending = null;
  } catch {
    notice.textContent = 'Petición sin confirmar. Puedes reenviar la misma.';
  } finally {
    sending = false;
    render(token ? current : null);
  }
}

async function refresh() {
  if (!token) return;
  if (!sending) {
    try {
      const requestedToken = token;
      const revision = requestRevision;
      const response = await fetch('/api/status', {headers: {Authorization: 'Bearer ' + token}});
      if (response.status === 401 && token === requestedToken) {
        sessionStorage.removeItem('karaflow-guest');
        token = null;
        pending = null;
        render(null);
        notice.textContent = 'La sesión cambió. Abre el nuevo enlace del anfitrión.';
        return;
      }
      if (!response.ok) throw new Error('unavailable');
      const state = await response.json();
      if (!sending && token === requestedToken && revision === requestRevision) {
        render(state);
      }
    } catch {
      notice.textContent = 'No se puede conectar. Comprobaremos la cola al restablecerse.';
    }
  }
  setTimeout(refresh, 1200);
}

async function connect() {
  const fragment = location.hash;
  const invite = [libraryLink.hash, queueLink.hash].includes(fragment) ? '' : fragment.slice(1);
  try {
    if (invite) {
      // A reload of the invitation can reuse an existing participant, if still valid.
      const previous = token && sessionStorage.getItem('karaflow-invite') === invite;
      if (!previous || !(await fetch('/api/status', {
        headers: {Authorization: 'Bearer ' + token},
      })).ok) {
        const response = await post('/api/join', {invite});
        const data = await response.json();
        if (!response.ok) {
          notice.textContent = errors[data.code] ?? 'Invitación no válida.';
          return;
        }
        token = data.token;
        sessionStorage.setItem('karaflow-guest', token);
        sessionStorage.setItem('karaflow-invite', invite);
      }
      history.replaceState(null, '', '/');
    }
    if (!token) {
      notice.textContent = 'Abre el enlace que te envíe el anfitrión.';
      return;
    }
    notice.textContent = '';
    suggestionPanel.hidden = false;
    void refresh();
  } catch {
    notice.textContent = 'No se pudo abrir la invitación. Comprueba la red y recarga.';
  }
}

suggestionForm.addEventListener('submit', async event => {
  event.preventDefault();
  const [title, artist] = ['title', 'artist'].map(name => suggestionForm.elements[name].value.trim());
  if (!title || !artist) {
    suggestionNotice.textContent = 'Indica el título y el artista.';
    return;
  }
  const button = suggestionForm.querySelector('button');
  button.disabled = true;
  suggestionNotice.textContent = '';
  try {
    const response = await post('/api/suggestions', {title, artist});
    const {code} = await response.json();
    const messages = {
      suggested: 'Sugerencia guardada para el anfitrión.',
      'already-suggested': 'Ya enviaste esta sugerencia.',
      'suggestion-limit': 'Has alcanzado el límite de sugerencias de esta sesión.',
      'guest-required': 'Abre el enlace vigente del anfitrión.',
      'invalid-body': 'Revisa el título y el artista.',
    };
    suggestionNotice.textContent = messages[code] ?? 'No se pudo guardar la sugerencia. Vuelve a intentarlo.';
    if (response.ok) suggestionForm.reset();
  } catch {
    suggestionNotice.textContent = 'No se pudo confirmar el envío. Puedes volver a intentarlo.';
  } finally {
    button.disabled = false;
  }
});

retry.addEventListener('click', enqueue);
filterButton.addEventListener('click', () => {
  filters.hidden = !filters.hidden;
  filterButton.setAttribute('aria-expanded', String(!filters.hidden));
});
queuePrevious.addEventListener('click', () => {
  queuePage -= 1;
  renderQueue(current?.queue ?? []);
});
queueNext.addEventListener('click', () => {
  queuePage += 1;
  renderQueue(current?.queue ?? []);
});
for (const [view, link] of [['library', libraryLink], ['queue', queueLink]]) {
  link.addEventListener('click', event => {
    if (!window.matchMedia('(max-width: 55.999rem)').matches) return;
    event.preventDefault();
    shell.dataset.view = view;
    libraryLink.toggleAttribute('aria-current', view === 'library');
    queueLink.toggleAttribute('aria-current', view === 'queue');
    link.setAttribute('aria-current', 'page');
    window.scrollTo(0, 0);
  });
}
void connect();

const repositoryForm = document.getElementById('guest-repository-search');
const repositoryNotice = document.getElementById('guest-repository-notice');
const repositoryResults = document.getElementById('guest-repository-results');
const repositorySelect = repositoryForm.elements.source;
let repositoryToken = null;

suggestionPanel.addEventListener('toggle', async () => {
  if (!suggestionPanel.open || !token || repositoryToken === token) return;
  const requestedToken = token;
  try {
    const response = await fetch('/api/song-requests', {
      headers: {Authorization: 'Bearer ' + requestedToken},
    });
    if (!response.ok || requestedToken !== token) return;
    const {sources} = await response.json();
    if (requestedToken !== token) return;
    repositorySelect.replaceChildren(...sources.map(source => new Option(source.name, source.id)));
    repositoryForm.hidden = sources.length === 0;
    repositoryToken = requestedToken;
  } catch {
    repositoryNotice.textContent = 'No se pudo consultar la lista de repositorios.';
  }
});

repositorySelect.addEventListener('change', () => repositoryResults.replaceChildren());
repositoryForm.addEventListener('submit', async event => {
  event.preventDefault();
  const source = repositorySelect.value;
  const q = repositoryForm.elements.q.value.trim();
  if (!q) return;
  const submit = repositoryForm.querySelector('button');
  submit.disabled = repositorySelect.disabled = true;
  repositoryResults.replaceChildren();
  repositoryNotice.textContent = 'Buscando…';
  try {
    const response = await post('/api/song-requests', {action: 'search', source, q});
    if (!response.ok) throw new Error();
    const data = await response.json();
    repositoryNotice.textContent = data.total === 0 ? 'No se encontraron canciones.' :
      data.results.length < data.total ? 'Afina la búsqueda para ver más coincidencias.' : '';
    for (const song of data.results) {
      const row = document.createElement('li');
      const name = document.createElement('strong');
      const request = document.createElement('button');
      name.textContent = song.name;
      request.type = 'button';
      request.textContent = 'Solicitar descarga';
      request.setAttribute('aria-label', 'Solicitar descarga de ' + song.name);
      request.addEventListener('click', async () => {
        request.disabled = true;
        try {
          const sent = await post('/api/song-requests', {action: 'recommend', source, song: song.id});
          const {code} = await sent.json();
          if (!sent.ok) {
            repositoryNotice.textContent = code === 'slow-down'
              ? 'Espera un momento antes de volver a intentarlo.'
              : 'No se pudo guardar la solicitud.';
            request.disabled = false;
            return;
          }
          request.textContent = 'Solicitada';
          repositoryNotice.textContent = 'El anfitrión puede aprobar y descargar la canción.';
        } catch {
          repositoryNotice.textContent = 'No se pudo confirmar el envío de la solicitud.';
          request.disabled = false;
        }
      });
      row.append(name, request);
      repositoryResults.append(row);
    }
  } catch {
    repositoryNotice.textContent = 'No se pudo buscar en el repositorio. Inténtalo en un momento.';
  } finally {
    submit.disabled = repositorySelect.disabled = false;
  }
});
