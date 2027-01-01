// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0
'use strict';

const $ = id => document.getElementById(id);
const phases = {
  home: 'KaraFlow está en el menú principal.',
  players: 'KaraFlow está en la pantalla de jugadores.',
  ready: 'KaraFlow está listo.',
  loading: 'Preparando la canción…',
  playing: 'Turno en reproducción.',
  paused: 'Partida en pausa.',
  resuming: 'Reanudando partida…',
  results: 'Marcadores en la tele.',
  transition: 'KaraFlow está cambiando de pantalla…',
  unavailable: 'Comprueba la pantalla de KaraFlow en el Mac.',
  offline: 'KaraFlow está desconectado.',
};
const issues = {
  'not-ready': 'KaraFlow aún no puede ejecutar esta orden.',
  'queue-first': 'Inicia la primera petición de la cola.',
  'stale-instance': 'KaraFlow se reinició. Espera a que se actualice el mando.',
  'not-head': 'La primera petición cambió. Vuelve a intentarlo.',
  'navigation-unavailable': 'Esta copia de KaraFlow requiere el adaptador actualizado.',
  'start-unconfirmed': 'Comprueba el estado del turno y vuelve a intentarlo desde la cola.',
  'stale-run': 'Ese turno ya terminó.',
  'stop-blocked': 'El juego está cambiando de pantalla o tiene un aviso abierto.',
  'already-queued': 'Esta canción ya está en la cola.',
  'turn-in-progress': 'Ese turno ya está en curso.',
  'queue-changed': 'La cola cambió. Vuelve a elegir la posición.',
};

function setFeedback(text, kind = 'info') {
  const feedback = $('feedback');
  feedback.textContent = text;
  if (!text) {
    delete feedback.dataset.kind;
    feedback.setAttribute('role', 'status');
    return;
  }
  feedback.dataset.kind = kind;
  feedback.setAttribute('role', kind === 'error' ? 'alert' : 'status');
  if (kind === 'error') {
    const rect = feedback.getBoundingClientRect();
    if (rect.top < 0 || rect.bottom > window.innerHeight) {
      feedback.scrollIntoView({block: 'nearest'});
    }
  }
}

function formatIssue(data, fallback = 'No se pudo completar la orden.') {
  const code = data?.code;
  const limit = Number.isInteger(data?.limit) ? data.limit : null;
  if (code === 'queue-limit') {
    return limit
      ? `La cola está llena (máximo ${limit} canciones). Espera a que termine una o quita alguna.`
      : 'La cola está llena. Espera a que termine una canción o quita alguna.';
  }
  if (code === 'session-request-limit') {
    return limit
      ? `Esta sesión alcanzó el límite de ${limit} peticiones. Reinicia KaraFlow en el Mac para aceptar más.`
      : 'Esta sesión alcanzó el límite de peticiones. Reinicia KaraFlow en el Mac para aceptar más.';
  }
  if (code === 'guest-queue-limit') {
    return limit
      ? `Se alcanzó el límite de ${limit} canciones por invitado en la cola.`
      : 'Se alcanzó el límite de canciones por invitado en la cola.';
  }
  return issues[code] ?? fallback;
}
const controls = ['prepare', 'confirm', 'lobby', 'start', 'pause', 'skip', 'stop', 'autoplay'];
const TOKEN_KEY = 'karaflow-mobile-host';
const STATUS_TIMEOUT_MS = 5000;
const ACTION_TIMEOUT_MS = 8000;
const SOURCE_SEARCH_TIMEOUT_MS = 30000;
const SOURCE_INSTALL_TIMEOUT_MS = 100000;
const sourceErrors = {
  'source-busy': 'Ya hay una operación en curso. Espera a que termine.',
  'source-unavailable': 'El repositorio no está disponible. Inténtalo más tarde.',
  'source-timeout': 'El repositorio tardó demasiado en responder. Inténtalo de nuevo.',
  'source-too-large': 'El repositorio es demasiado grande para consultarlo desde KaraFlow.',
  'song-unavailable': 'La canción ya no está en el repositorio. Repite la búsqueda.',
  'already-installed': 'Ya existe una carpeta con ese nombre en la biblioteca.',
  'invalid-package': 'La carpeta debe contener un TXT de UltraStar y el audio que indica el TXT.',
  'package-too-large': 'Este paquete supera el tamaño admitido.',
  'import-unavailable': 'No se pudo copiar la canción a la biblioteca.',
};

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

function captureFragment() {
  const fragment = location.hash.slice(1);
  if (/^[A-Za-z0-9_-]{32}$/.test(fragment)) {
    writeStorage(TOKEN_KEY, fragment);
    history.replaceState(null, '', location.pathname);
    return fragment;
  }
  return null;
}

let token = captureFragment() ?? readStorage(TOKEN_KEY);
let state;
let sending = false;
let revision = 0;
let queueKey;
let catalogKey;
let refreshTimer = null;
let refreshController = null;
let sourcesLoadedToken = null;
let sourcesLoading = false;
let sourcesRetryAfter = 0;
let sourcePending = false;
let reloadExpected = false;
let reloadSeen = false;
let catalogBeforeAction = null;
const installedSongs = new Set();
const auth = () => ({Authorization: 'Bearer ' + token});
const search = new CatalogSearch((route, signal) => fetch(route.slice(1), {headers: auth(), signal}), render);

function setSourceNotice(text, kind = 'info') {
  const element = $('song-source-notice');
  element.textContent = text;
  if (!text) {
    delete element.dataset.kind;
    element.setAttribute('role', 'status');
    return;
  }
  element.dataset.kind = kind;
  element.setAttribute('role', kind === 'error' ? 'alert' : 'status');
}

function resetSongSources() {
  sourcesLoadedToken = null;
  sourcesRetryAfter = 0;
  reloadExpected = false;
  reloadSeen = false;
  catalogBeforeAction = null;
  installedSongs.clear();
  $('song-sources').hidden = true;
  $('song-source-search').hidden = false;
  $('song-source').replaceChildren();
  $('song-source-results').replaceChildren();
  setSourceNotice('');
  $('song-source-progress').textContent = '';
}

function updateSongSources(current) {
  if (!reloadExpected || !current) return;
  if (current.catalogReloadPending) {
    reloadSeen = true;
    $('song-source-progress').textContent =
      'Pendiente de recarga. KaraFlow actualizará el catálogo en cuanto pueda hacerlo entre canciones.';
  } else if (reloadSeen || current.catalogRevision !== catalogBeforeAction) {
    reloadExpected = false;
    reloadSeen = false;
    $('song-source-progress').textContent = 'Catálogo actualizado.';
  }
}

async function loadSongSources() {
  if (!token || sourcesLoading || sourcesLoadedToken === token || Date.now() < sourcesRetryAfter) return;
  sourcesLoading = true;
  const requestedToken = token;
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), ACTION_TIMEOUT_MS);
  try {
    const response = await fetch('api/song-sources', {
      headers: {Authorization: 'Bearer ' + requestedToken},
      signal: controller.signal,
    });
    if (token !== requestedToken) return;
    if (response.status === 401) {
      clearToken();
      state = null;
      $('phase').textContent = 'Escanea el QR privado vigente en el panel del Mac.';
      render();
      return;
    }
    if (response.status === 404) {
      sourcesLoadedToken = requestedToken;
      $('song-sources').hidden = true;
      return;
    }
    $('song-sources').hidden = false;
    if (!response.ok) {
      $('song-source-search').hidden = true;
      setSourceNotice('No se pudieron cargar los repositorios configurados.', 'error');
      sourcesLoadedToken = requestedToken;
      return;
    }
    const {sources = []} = await response.json();
    if (token !== requestedToken) return;
    const select = $('song-source');
    select.replaceChildren(...sources.map(source => new Option(source.name, source.id)));
    $('song-source-search').hidden = sources.length === 0;
    setSourceNotice(sources.length === 0 ? 'No hay repositorios configurados.' : '');
    sourcesLoadedToken = requestedToken;
  } catch {
    sourcesRetryAfter = Date.now() + 5000;
  } finally {
    clearTimeout(timeout);
    sourcesLoading = false;
  }
}

async function songSourceRequest(body, waiting, onSuccess, {timeoutMs = SOURCE_SEARCH_TIMEOUT_MS, onError} = {}) {
  if (sourcePending || !token) return;
  sourcePending = true;
  setSourceNotice(waiting);
  const requestedToken = token;
  const revisionBefore = state?.catalogRevision;
  const section = $('song-sources');
  const fields = Array.from(section.querySelectorAll('button, input, select'));
  for (const field of fields) field.disabled = true;
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetch('api/song-sources', {
      method: 'POST',
      headers: {Authorization: 'Bearer ' + requestedToken, 'Content-Type': 'application/json'},
      body: JSON.stringify(body),
      signal: controller.signal,
    });
    const data = await response.json().catch(() => ({}));
    if (token !== requestedToken) return;
    if (response.status === 401) {
      clearToken();
      state = null;
      $('phase').textContent = 'Escanea el QR privado vigente en el panel del Mac.';
      render();
      return;
    }
    if (!response.ok) {
      setSourceNotice(sourceErrors[data.code] ?? 'No se pudo completar la operación.', 'error');
      onError?.(data);
      return;
    }
    setSourceNotice('');
    if (data.catalogReloadPending) {
      catalogBeforeAction = revisionBefore;
      reloadExpected = true;
      reloadSeen = false;
      $('song-source-progress').textContent = 'Pendiente de recarga del catálogo.';
      updateSongSources(state);
    }
    onSuccess?.(data);
  } catch {
    if (token !== requestedToken) return;
    setSourceNotice(
      controller.signal.aborted
        ? 'La operación tardó demasiado. Inténtalo de nuevo.'
        : 'Se perdió la conexión con KaraFlow.',
      'error',
    );
  } finally {
    clearTimeout(timeout);
    sourcePending = false;
    for (const field of fields) {
      field.disabled = field.dataset.installed === 'true';
    }
  }
}

function render() {
  $('controls').hidden = !state;
  if (!state) return;
  const queue = state.queue;
  const first = queue[0];
  const running = Boolean(state.active);
  const song = running ? state.activeSong ?? first?.song : first?.song;
  $('phase').textContent = state.screen === 'lobby' ? 'Sala de espera en la tele.' : phases[state.phase] ?? 'KaraFlow está ocupado.';
  $('turn-label').textContent = running ? 'En reproducción' : 'Siguiente turno';
  $('song-title').textContent = song?.title ?? (running ? 'Partida en curso' : 'Cola vacía');
  $('song-artist').textContent = song?.artist ?? '';
  $('prepare').hidden = state.phase !== 'home';
  $('confirm').hidden = state.phase !== 'players';
  $('lobby').hidden = state.phase !== 'ready' || state.screen === 'lobby';
  $('start').hidden = state.phase !== 'ready'
    || !['waiting', 'starting'].includes(first?.phase);
  $('start').textContent = first?.phase === 'starting' ? 'Confirmar inicio' : 'Iniciar turno';
  for (const id of controls) $(id).disabled = sending;
  $('playback').hidden = !running || !['playing', 'paused', 'resuming'].includes(state.phase);
  $('pause').textContent = state.phase === 'paused' ? 'Reanudar' : 'Pausar';
  $('skip').textContent = queue.some(turn => turn.phase === 'waiting') ? 'Siguiente canción' : 'Saltar canción';
  $('autoplay').checked = Boolean(state.autoplay?.enabled);
  const seconds = state.autoplay?.seconds;
  $('countdown').hidden = seconds == null;
  $('countdown').textContent = seconds == null ? '' : `Siguiente turno en ${seconds} s`;
  const key = JSON.stringify([queue, sending]);
  if (key !== queueKey) {
    queueKey = key;
    $('queue').replaceChildren(...queue.map((turn, index) => {
      const row = document.createElement('li');
      const name = document.createElement('strong');
      const detail = document.createElement('small');
      name.textContent = turn.song.title;
      detail.textContent = [turn.song.artist, turn.song.variant].filter(Boolean).join(' · ');
      row.append(name, detail);
      if (['waiting', 'stale'].includes(turn.phase)) {
        const actions = document.createElement('div');
        actions.className = 'queue-actions';
        if (turn.phase === 'waiting') {
          for (const [step, label] of [[-1, 'Subir'], [1, 'Bajar']]) {
            const neighbor = queue[index + step];
            const move = document.createElement('button');
            move.type = 'button';
            move.className = 'secondary';
            move.textContent = label;
            move.setAttribute('aria-label', label + ' ' + turn.song.title);
            move.disabled = sending || neighbor?.phase !== 'waiting';
            move.addEventListener('click', () => {
              const [first, second] = step < 0 ? [turn, neighbor] : [neighbor, turn];
              void send('api/queue/reorder', {firstId: first.id, secondId: second.id});
            });
            actions.append(move);
          }
        }
        const remove = document.createElement('button');
        remove.type = 'button';
        remove.className = 'secondary';
        remove.textContent = 'Quitar';
        remove.setAttribute('aria-label', 'Quitar ' + turn.song.title);
        remove.disabled = sending;
        remove.addEventListener('click', () => void send('api/queue/remove', {turnId: turn.id}));
        actions.append(remove);
        row.append(actions);
      }
      return row;
    }));
  }
  $('empty').hidden = queue.length > 0;
  $('queue-title').textContent = queue.length ? `Cola · ${queue.length}` : 'Cola';
  updateSongSources(state);
  search.update(state);
  const songs = state.catalogRevision ? search.results : state.catalog ?? [];
  const lookup = JSON.stringify([state.instance, songs, queue, sending]);
  if (lookup !== catalogKey) {
    catalogKey = lookup;
    $('catalog-results').replaceChildren(...songs.map(song => {
      const row = document.createElement('li');
      const name = document.createElement('strong');
      const detail = document.createElement('small');
      const button = document.createElement('button');
      name.textContent = song.title;
      detail.textContent = [song.artist, song.variant].filter(Boolean).join(' · ');
      const queued = queue.some(turn => turn.song.id === song.id && turn.phase !== 'stale');
      button.textContent = queued ? 'En cola' : 'Añadir';
      button.disabled = sending || queued;
      button.type = 'button';
      button.setAttribute('aria-label', 'Añadir ' + song.title + ' a la cola');
      button.addEventListener('click', () => {
        const nonce = crypto.getRandomValues(new Uint8Array(16));
        const requestId = [...nonce].map(byte => byte.toString(16).padStart(2, '0')).join('');
        void send('api/queue/add', {instance: state?.instance, requestId, songId: song.id});
      });
      row.append(name, detail, button);
      return row;
    }));
  }
}

function pausePolling() {
  clearTimeout(refreshTimer);
  refreshTimer = null;
  const active = refreshController;
  refreshController = null;
  active?.abort();
}

function clearToken() {
  removeStorage(TOKEN_KEY);
  token = null;
  pausePolling();
  resetSongSources();
}

function scheduleRefresh(delay = 800) {
  clearTimeout(refreshTimer);
  if (!token || document.hidden) return;
  refreshTimer = setTimeout(refresh, delay);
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
  const timeout = setTimeout(() => controller.abort(), STATUS_TIMEOUT_MS);
  const observed = revision;
  const requestedToken = token;
  try {
    const response = await fetch('api/status', {
      headers: {Authorization: 'Bearer ' + requestedToken},
      signal: controller.signal,
    });
    if (revision !== observed || token !== requestedToken) return;
    if (response.status === 401) {
      clearToken();
      state = null;
      $('phase').textContent = 'Escanea el QR privado vigente en el panel del Mac.';
      render();
      return;
    }
    if (!response.ok) throw new Error('unavailable');
    const snapshot = await response.json();
    if (revision !== observed || token !== requestedToken) return;
    state = snapshot;
    render();
    void loadSongSources();
  } catch {
    if (controller.signal.aborted && refreshController !== controller) return;
    if (revision !== observed || token !== requestedToken) return;
    state = null;
    $('phase').textContent = 'Sin conexión con KaraFlow. Comprueba que esté abierto en el Mac.';
    render();
  } finally {
    clearTimeout(timeout);
    if (refreshController === controller) refreshController = null;
  }
  scheduleRefresh();
}

async function send(route, body) {
  if (sending || !state) return;
  revision += 1;
  sending = true;
  pausePolling();
  render();
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), ACTION_TIMEOUT_MS);
  try {
    const response = await fetch(route, {
      method: 'POST',
      headers: {...auth(), 'Content-Type': 'application/json'},
      body: JSON.stringify(body),
      signal: controller.signal,
    });
    const data = await response.json().catch(() => ({}));
    if (response.status === 401) {
      clearToken();
      state = null;
      $('phase').textContent = 'Escanea el QR privado vigente en el panel del Mac.';
      setFeedback('');
    } else if (response.ok) {
      setFeedback('');
    } else {
      setFeedback(formatIssue(data), 'error');
    }
  } catch {
    setFeedback('No se pudo confirmar la orden.', 'error');
  } finally {
    clearTimeout(timeout);
    sending = false;
    if (token) await refresh();
    else render();
  }
}

function wake() {
  if (document.hidden) return;
  if (token && !sending) void refresh();
}

for (const [id, action] of [['prepare', 'setup'], ['confirm', 'confirm'], ['lobby', 'lobby']]) {
  $(id).addEventListener('click', () => void send('api/session/navigate', {instance: state?.instance, action}));
}
$('start').addEventListener('click', () => void send('api/queue/start', {turnId: state?.queue[0]?.id}));
$('autoplay').addEventListener('change', event => void send('api/autoplay', {enabled: event.target.checked}));
for (const [id, action] of [['pause', 'pause'], ['skip', 'skip'], ['stop', 'cancel']]) {
  $(id).addEventListener('click', () => {
    if (!state?.active) return;
    void send('api/run/control', {instance: state.instance, runId: state.active.runId,
      action: id === 'pause' && state.phase === 'paused' ? 'resume' : action});
  });
}
$('song-source').addEventListener('change', () => {
  $('song-source-results').replaceChildren();
  setSourceNotice('');
});
$('song-source-search').addEventListener('submit', event => {
  event.preventDefault();
  const source = $('song-source').value;
  if (!source) return;
  $('song-source-results').replaceChildren();
  void songSourceRequest(
    {action: 'search', source, q: $('song-source-query').value.trim()},
    'Buscando…',
    data => {
      setSourceNotice(
        data.total === 0
          ? 'No se encontraron canciones.'
          : data.total > data.results.length
            ? `Mostrando ${data.results.length} de ${data.total}. Afina la búsqueda para ver el resto.`
            : `${data.total} ${data.total === 1 ? 'canción encontrada' : 'canciones encontradas'}.`,
      );
      const list = $('song-source-results');
      for (const song of data.results) {
        const row = document.createElement('li');
        const name = document.createElement('strong');
        const button = document.createElement('button');
        const installedKey = `${source}:${song.id}`;
        const already = installedSongs.has(installedKey);
        name.textContent = song.name;
        button.type = 'button';
        button.textContent = already ? 'En biblioteca' : 'Descargar';
        button.disabled = already;
        if (already) button.dataset.installed = 'true';
        button.setAttribute('aria-label', 'Descargar ' + song.name);
        button.addEventListener('click', () => {
          void songSourceRequest(
            {action: 'install', source, song: song.id},
            `Descargando ${song.name}…`,
            () => {
              installedSongs.add(installedKey);
              button.dataset.installed = 'true';
              button.textContent = 'En biblioteca';
              setSourceNotice(`${song.name} se guardó en la biblioteca.`, 'ok');
            },
            {
              timeoutMs: SOURCE_INSTALL_TIMEOUT_MS,
              onError: data => {
                if (data?.code === 'already-installed') {
                  installedSongs.add(installedKey);
                  button.dataset.installed = 'true';
                  button.textContent = 'En biblioteca';
                }
              },
            },
          );
        });
        row.append(name, button);
        list.append(row);
      }
    },
    {timeoutMs: SOURCE_SEARCH_TIMEOUT_MS},
  );
});
$('song-source-reload').addEventListener('click', () => {
  void songSourceRequest({action: 'reload'}, 'Solicitando recarga…', undefined, {timeoutMs: ACTION_TIMEOUT_MS});
});
document.addEventListener('visibilitychange', () => {
  if (document.hidden) pausePolling();
  else wake();
});
window.addEventListener('pageshow', wake);
window.addEventListener('online', wake);
window.addEventListener('hashchange', () => {
  const incoming = captureFragment();
  if (incoming) {
    if (incoming !== token) resetSongSources();
    token = incoming;
    if (!sending) void refresh();
  }
});
if (token) {
  void refresh();
} else {
  $('phase').textContent = 'Escanea el QR privado en el panel del Mac.';
}
