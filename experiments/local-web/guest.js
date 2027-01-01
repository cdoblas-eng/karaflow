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
function setStatus(element, text, kind = 'info') {
  element.textContent = text;
  if (!text) {
    delete element.dataset.kind;
    element.setAttribute('role', 'status');
    return;
  }
  element.dataset.kind = kind;
  element.setAttribute('role', kind === 'error' ? 'alert' : 'status');
}

function formatError(data, fallback) {
  const code = data?.code;
  const limit = Number.isInteger(data?.limit) ? data.limit : null;
  const messages = {
    'invalid-invite': 'Pide al anfitrión el enlace actual de invitados.',
    'guest-limit': limit
      ? `La sesión está llena (máximo ${limit} invitados).`
      : 'La sesión ya alcanzó el límite de invitados.',
    'guest-queue-limit': limit
      ? `Ya tienes ${limit} canciones en la cola. Espera a que termine una para pedir otra.`
      : 'Ya tienes el máximo de canciones permitidas en la cola. Espera a que termine una para pedir otra.',
    'queue-limit': limit
      ? `La cola está llena (máximo ${limit} canciones). Espera a que termine una para pedir otra.`
      : 'La cola está llena. Espera a que termine una canción para pedir otra.',
    'session-request-limit': limit
      ? `Esta sesión alcanzó el límite de ${limit} peticiones. Pide al anfitrión que reinicie la sesión.`
      : 'Esta sesión alcanzó el límite de peticiones. Pide al anfitrión que reinicie la sesión.',
    'slow-down': 'Vas muy rápido. Espera un momento antes de hacer otra petición.',
    'already-queued': 'Esta versión ya está en la cola.',
    'invalid-id': 'Esa variante ya no está disponible.',
    'stale-instance': 'KaraFlow se reinició. Vuelve a elegir la canción.',
    'engine-unavailable': 'El juego no está disponible ahora.',
    'suggestion-limit': limit
      ? `Has alcanzado el límite de ${limit} sugerencias y solicitudes en esta sesión.`
      : 'Has alcanzado el límite de sugerencias y solicitudes de esta sesión.',
    'guest-required': 'La sesión cambió. Abre el nuevo enlace del anfitrión.',
    'invalid-body': 'Revisa el título y el artista.',
    'source-busy': 'Hay otra búsqueda o descarga en curso. Espera un momento.',
    'source-unavailable': 'El repositorio no está disponible ahora. Inténtalo en un momento.',
    'source-timeout': 'El repositorio tardó demasiado en responder. Inténtalo en un momento.',
    'song-unavailable': 'La canción ya no está en el repositorio. Repite la búsqueda.',
  };
  return messages[code] ?? fallback;
}
const TOKEN_KEY = 'karaflow-guest';
const INVITE_KEY = 'karaflow-invite';
const STATUS_TIMEOUT_MS = 5000;
const ACTION_TIMEOUT_MS = 8000;
const REPOSITORY_TIMEOUT_MS = 15000;
const DISCONNECTED_NOTICE = 'No se puede conectar. Comprobaremos la cola al restablecerse.';

function readStorage(key) {
  try {
    const saved = localStorage.getItem(key);
    if (saved) return saved;
  } catch {}
  try {
    const legacy = sessionStorage.getItem(key);
    if (legacy) {
      try { localStorage.setItem(key, legacy); } catch {}
      return legacy;
    }
  } catch {}
  return null;
}

function writeStorage(key, value) {
  try { localStorage.setItem(key, value); } catch {}
  try { sessionStorage.setItem(key, value); } catch {}
}

function removeStorage(key) {
  try { localStorage.removeItem(key); } catch {}
  try { sessionStorage.removeItem(key); } catch {}
}

async function requestJson(route, options = {}, timeoutMs = ACTION_TIMEOUT_MS, controller = new AbortController()) {
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetch(route, {...options, signal: controller.signal});
    const data = await response.json().catch(() => ({}));
    return {response, data};
  } finally {
    clearTimeout(timer);
  }
}

let token = readStorage(TOKEN_KEY);
let pending = null;
let sending = false;
let connecting = false;
let disconnected = false;
let current = null;
let renderKey;
let queueKey;
let queuePage = 0;
let requestRevision = 0;
let refreshTimer = null;
let refreshController = null;

const post = (route, body, timeoutMs = ACTION_TIMEOUT_MS) => requestJson(route, {
  method: 'POST',
  headers: {'Content-Type': 'application/json', ...(token ? {Authorization: 'Bearer ' + token} : {})},
  body: JSON.stringify(body),
}, timeoutMs);

const search = new CatalogSearch((route, signal) => fetch(route, {
  headers: {Authorization: 'Bearer ' + token},
  signal,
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

function pausePolling() {
  clearTimeout(refreshTimer);
  refreshTimer = null;
  const active = refreshController;
  refreshController = null;
  active?.abort();
}

function clearSession(clearInvite = true) {
  removeStorage(TOKEN_KEY);
  if (clearInvite) removeStorage(INVITE_KEY);
  token = null;
  pausePolling();
}

function scheduleRefresh(delay = 1200) {
  clearTimeout(refreshTimer);
  if (!token || document.hidden) return;
  refreshTimer = setTimeout(refresh, delay);
}

async function rejoinSavedInvite(expectedToken) {
  const savedInvite = readStorage(INVITE_KEY);
  if (!savedInvite) return false;
  try {
    const {response, data} = await requestJson('/api/join', {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({invite: savedInvite}),
    }, ACTION_TIMEOUT_MS);
    if (token !== expectedToken) return false;
    if (response.ok && data.token) {
      token = data.token;
      writeStorage(TOKEN_KEY, token);
      return true;
    }
    if (response.status === 403) removeStorage(INVITE_KEY);
  } catch {}
  return false;
}

async function enqueue() {
  if (sending || !pending) return;
  sending = true;
  requestRevision += 1;
  render(current);
  try {
    const requestedToken = token;
    let {response, data} = await post('/api/queue', pending);
    if (response.status === 401 && token === requestedToken && await rejoinSavedInvite(requestedToken)) {
      ({response, data} = await post('/api/queue', pending));
    }
    if (current && data.turn && ['waiting', 'starting', 'playing'].includes(data.turn.phase)
        && !current.queue.some(turn => turn.id === data.turn.id)) {
      current = {...current, queue: [...current.queue, data.turn]};
    }
    if (response.status === 401) {
      clearSession();
      setStatus(notice, 'La sesión cambió. Abre el nuevo enlace del anfitrión.', 'error');
    } else if (response.ok) {
      setStatus(notice, 'Petición añadida a la cola.', 'ok');
    } else {
      setStatus(notice, formatError(data, 'No se pudo añadir la petición.'), 'error');
    }
    pending = null;
  } catch {
    setStatus(notice, 'Petición sin confirmar. Puedes reenviar la misma.', 'error');
  } finally {
    sending = false;
    render(token ? current : null);
    if (token && !refreshTimer && !refreshController) scheduleRefresh();
  }
}

async function refresh() {
  clearTimeout(refreshTimer);
  refreshTimer = null;
  if (!token) return;
  if (sending) {
    scheduleRefresh();
    return;
  }
  refreshController?.abort();
  const controller = new AbortController();
  refreshController = controller;
  const requestedToken = token;
  const revision = requestRevision;
  try {
    const {response, data: state} = await requestJson('/api/status', {
      headers: {Authorization: 'Bearer ' + requestedToken},
    }, STATUS_TIMEOUT_MS, controller);
    if (response.status === 401 && token === requestedToken) {
      if (await rejoinSavedInvite(requestedToken)) {
        scheduleRefresh(0);
        return;
      }
      clearSession();
      pending = null;
      render(null);
      setStatus(notice, 'La sesión cambió. Abre el nuevo enlace del anfitrión.', 'error');
      return;
    }
    if (!response.ok) throw new Error('unavailable');
    if (disconnected) {
      disconnected = false;
      if (notice.textContent === DISCONNECTED_NOTICE) setStatus(notice, '');
    }
    if (!sending && token === requestedToken && revision === requestRevision) {
      if (pending && state.instance !== pending.instance) {
        pending = null;
        setStatus(notice, formatError({code: 'stale-instance'}, ''), 'error');
      } else if (pending && state.queue?.some(turn => turn.song?.id === pending.songId
          && ['waiting', 'starting', 'playing'].includes(turn.phase))) {
        pending = null;
        setStatus(notice, 'Petición añadida a la cola.', 'ok');
      }
      render(state);
    }
  } catch {
    if (controller.signal.aborted && refreshController !== controller) return;
    if (token === requestedToken) {
      disconnected = true;
      setStatus(notice, DISCONNECTED_NOTICE, 'error');
    }
  } finally {
    if (refreshController === controller) refreshController = null;
  }
  scheduleRefresh();
}

async function connect() {
  if (connecting) return;
  connecting = true;
  const fragment = location.hash;
  const hashInvite = [libraryLink.hash, queueLink.hash].includes(fragment) ? '' : fragment.slice(1);
  const invite = hashInvite || (!token ? readStorage(INVITE_KEY) ?? '' : '');
  try {
    if (invite) {
      // A reload of the invitation can reuse an existing participant, if still valid.
      let reuse = false;
      if (token && readStorage(INVITE_KEY) === invite) {
        try {
          const {response} = await requestJson('/api/status', {
            headers: {Authorization: 'Bearer ' + token},
          }, STATUS_TIMEOUT_MS);
          reuse = response.ok;
        } catch {
          throw new Error('offline');
        }
      }
      if (!reuse) {
        const {response, data} = await requestJson('/api/join', {
          method: 'POST',
          headers: {'Content-Type': 'application/json'},
          body: JSON.stringify({invite}),
        }, ACTION_TIMEOUT_MS);
        if (!response.ok) {
          if (response.status === 403 && !hashInvite) removeStorage(INVITE_KEY);
          setStatus(notice, formatError(data, 'Invitación no válida.'), 'error');
          return;
        }
        token = data.token;
        writeStorage(TOKEN_KEY, token);
        writeStorage(INVITE_KEY, invite);
      }
      if (hashInvite) history.replaceState(null, '', '/');
    }
    if (!token) {
      setStatus(notice, 'Abre el enlace que te envíe el anfitrión.');
      return;
    }
    disconnected = false;
    setStatus(notice, '');
    suggestionPanel.hidden = false;
    void refresh();
  } catch {
    setStatus(notice, 'No se pudo abrir la invitación. Comprueba la red y recarga.', 'error');
  } finally {
    connecting = false;
  }
}

suggestionForm.addEventListener('submit', async event => {
  event.preventDefault();
  const [title, artist] = ['title', 'artist'].map(name => suggestionForm.elements[name].value.trim());
  if (!title || !artist) {
    setStatus(suggestionNotice, 'Indica el título y el artista.', 'error');
    return;
  }
  const button = suggestionForm.querySelector('button');
  button.disabled = true;
  setStatus(suggestionNotice, '');
  try {
    const {response, data} = await post('/api/suggestions', {title, artist});
    if (response.ok) {
      const text = data.code === 'already-suggested'
        ? 'Ya enviaste esta sugerencia.'
        : 'Sugerencia guardada para el anfitrión.';
      setStatus(suggestionNotice, text, data.code === 'already-suggested' ? 'info' : 'ok');
      suggestionForm.reset();
    } else {
      setStatus(
        suggestionNotice,
        formatError(data, 'No se pudo guardar la sugerencia. Vuelve a intentarlo.'),
        'error',
      );
    }
  } catch {
    setStatus(suggestionNotice, 'No se pudo confirmar el envío. Puedes volver a intentarlo.', 'error');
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
function wake() {
  if (document.hidden) return;
  if (token) void refresh();
  else void connect();
}

document.addEventListener('visibilitychange', () => {
  if (document.hidden) pausePolling();
  else wake();
});
window.addEventListener('pageshow', wake);
window.addEventListener('online', wake);
window.addEventListener('hashchange', () => {
  const fragment = location.hash;
  if (fragment && ![libraryLink.hash, queueLink.hash].includes(fragment)) {
    void connect();
  }
});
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
    const {response, data: {sources = []}} = await requestJson('/api/song-requests', {
      headers: {Authorization: 'Bearer ' + requestedToken},
    }, ACTION_TIMEOUT_MS);
    if (!response.ok || requestedToken !== token) return;
    repositorySelect.replaceChildren(...sources.map(source => new Option(source.name, source.id)));
    repositoryForm.hidden = sources.length === 0;
    repositoryToken = requestedToken;
  } catch {
    setStatus(repositoryNotice, 'No se pudo consultar la lista de repositorios.', 'error');
  }
});

repositorySelect.addEventListener('change', () => {
  repositoryResults.replaceChildren();
  setStatus(repositoryNotice, '');
});
repositoryForm.addEventListener('submit', async event => {
  event.preventDefault();
  const source = repositorySelect.value;
  const q = repositoryForm.elements.q.value.trim();
  if (!q) return;
  const submit = repositoryForm.querySelector('button');
  submit.disabled = repositorySelect.disabled = true;
  repositoryResults.replaceChildren();
  setStatus(repositoryNotice, 'Buscando…');
  try {
    const {response, data} = await post('/api/song-requests', {action: 'search', source, q}, REPOSITORY_TIMEOUT_MS);
    if (!response.ok) {
      const message = data.code === 'slow-down'
        ? 'Vas muy rápido. Espera un segundo antes de hacer otra búsqueda.'
        : formatError(data, 'No se pudo buscar en el repositorio. Inténtalo en un momento.');
      setStatus(repositoryNotice, message, 'error');
      return;
    }
    setStatus(
      repositoryNotice,
      data.total === 0 ? 'No se encontraron canciones.' :
        data.results.length < data.total ? 'Afina la búsqueda para ver más coincidencias.' : '',
    );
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
          const {response: sent, data: sentData} = await post('/api/song-requests',
            {action: 'recommend', source, song: song.id}, REPOSITORY_TIMEOUT_MS);
          if (!sent.ok) {
            const message = sentData.code === 'slow-down'
              ? 'Vas muy rápido. Espera un segundo antes de solicitar otra descarga.'
              : formatError(sentData, 'No se pudo guardar la solicitud.');
            setStatus(repositoryNotice, message, 'error');
            request.disabled = false;
            return;
          }
          request.textContent = 'Solicitada';
          if (sentData.code === 'already-suggested') {
            setStatus(repositoryNotice, 'Ya habías solicitado esta canción.');
          } else {
            setStatus(repositoryNotice, 'El anfitrión puede aprobar y descargar la canción.', 'ok');
          }
        } catch {
          setStatus(repositoryNotice, 'No se pudo confirmar el envío de la solicitud.', 'error');
          request.disabled = false;
        }
      });
      row.append(name, request);
      repositoryResults.append(row);
    }
  } catch {
    setStatus(repositoryNotice, 'No se pudo buscar en el repositorio. Inténtalo en un momento.', 'error');
  } finally {
    submit.disabled = repositorySelect.disabled = false;
  }
});
