// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

'use strict';

const elements = Object.fromEntries(
  ['phase', 'catalog', 'empty', 'active', 'last', 'notice', 'retry', 'invite', 'invite-url', 'invite-figure', 'invite-qr', 'queue', 'queue-empty', 'autoplay', 'auto-countdown', 'auto-issue', 'run-controls', 'pause-run', 'skip-run', 'cancel-run', 'host-mobile-invite', 'host-mobile-qr', 'host-mobile-url'].map(
    id => [id, document.getElementById(id)]
  )
);
const phases = {
  home: 'KaraFlow está en el menú principal.',
  players: 'KaraFlow está en la pantalla de jugadores.',
  ready: 'KaraFlow listo para cantar.',
  unavailable: 'Abre el selector de canciones en KaraFlow.',
  loading: 'Preparando la canción…',
  playing: 'Cantando',
  paused: 'Partida en pausa',
  resuming: 'Reanudando partida…',
  results: 'Resultados en KaraFlow.',
  transition: 'KaraFlow está cambiando de pantalla.',
  offline: 'KaraFlow no está disponible.',
};
const causes = {
  natural: 'Fin natural', skipped: 'Saltada', cancelled: 'Cancelada',
  error: 'Error al cargar', unknown: 'Causa desconocida',
};
const errors = {
  'invalid-id': 'La canción ya no está disponible. Actualizando el catálogo.',
  'busy': 'Ya hay una partida en marcha.',
  'conflict': 'El identificador de esta orden ya se usó con otra canción.',
  'not-ready': 'KaraFlow no está listo. Vuelve al selector de canciones.',
  'stale-instance': 'KaraFlow se reinició. Selecciona de nuevo la canción.',
  'not-head': 'Ese turno ya no está al principio de la cola.',
  'queue-first': 'Hay peticiones. Inicia el primer turno desde la cola.',
  'stale-turn': 'La petición ya no corresponde al catálogo. Retírala de la cola.',
  'limit': 'La sesión de prueba alcanzó el límite de inicios.',
  'selection-failed': 'KaraFlow no pudo seleccionar esa variante.',
  'stale-run': 'Ese turno ya terminó.',
  'stop-blocked': 'KaraFlow está cambiando de pantalla o tiene un aviso abierto. Inténtalo de nuevo cuando puedas cantar.',
  'already-queued': 'Esta canción ya está en la cola.',
  'turn-in-progress': 'Ese turno ya está en curso.',
  'stop-unavailable': 'Esta copia de KaraFlow no admite el control de fin de turno.',
};

function setNotice(text, kind = 'info') {
  elements.notice.textContent = text;
  if (!text) {
    delete elements.notice.dataset.kind;
    elements.notice.setAttribute('role', 'status');
    return;
  }
  elements.notice.dataset.kind = kind;
  elements.notice.setAttribute('role', kind === 'error' ? 'alert' : 'status');
  if (kind === 'error') {
    const rect = elements.notice.getBoundingClientRect();
    if (rect.top < 0 || rect.bottom > window.innerHeight) {
      elements.notice.scrollIntoView({block: 'nearest'});
    }
  }
}

function formatError(data, fallback = 'No se pudo completar la orden.') {
  const code = data?.code;
  const limit = Number.isInteger(data?.limit) ? data.limit : null;
  if (code === 'queue-limit') {
    return limit
      ? `La cola está llena (máximo ${limit} canciones). Espera a que termine una o quita alguna de la cola.`
      : 'La cola está llena. Espera a que termine una canción o quita alguna de la cola.';
  }
  if (code === 'session-request-limit') {
    return limit
      ? `Esta sesión alcanzó el límite de ${limit} peticiones. Reinicia KaraFlow para aceptar más.`
      : 'Esta sesión alcanzó el límite de peticiones. Reinicia KaraFlow para aceptar más.';
  }
  if (code === 'guest-queue-limit') {
    return limit
      ? `Se alcanzó el límite de ${limit} canciones por invitado en la cola.`
      : 'Se alcanzó el límite de canciones por invitado en la cola.';
  }
  return errors[code] ?? fallback;
}
let state = null;
let pending = null;
let sending = false;
let startRevision = 0;
let togglingAuto = false;
let catalogKey;
let queueKey;
const songButtons = [];
const search = new CatalogSearch((route, signal) => fetch(route, {signal}), render);

function render() {
  elements.phase.textContent = state ? phases[state.phase] : 'KaraFlow no está disponible.';
  updateSongSources(state);
  search.update(state);
  const catalog = state?.catalogRevision ? search.results : state?.catalog ?? [];
  const key = JSON.stringify([state?.instance, catalog]);
  if (key !== catalogKey) {
    catalogKey = key;
    elements.catalog.replaceChildren();
    songButtons.length = 0;
    for (const song of catalog) {
      const row = document.createElement('li');
      const detail = document.createElement('div');
      const title = document.createElement('strong');
      title.textContent = song.title;
      const subtitle = document.createElement('span');
      subtitle.textContent = song.artist + ' · ' + song.variant;
      detail.append(title, subtitle);
      const button = document.createElement('button');
      button.type = 'button';
      button.textContent = 'Iniciar';
      button.setAttribute('aria-label', 'Iniciar ' + song.title + ', ' + song.variant);
      button.addEventListener('click', () => {
        if (state?.phase !== 'ready' || state.queue.length || sending || pending) return;
        pending = {route: '/api/start',
          body: {instance: state.instance, requestId: crypto.randomUUID(), songId: song.id}};
        void start();
      });
      const add = document.createElement('button');
      add.type = 'button';
      add.className = 'secondary-button';
      add.setAttribute('aria-label', 'Añadir ' + song.title + ' a la cola');
      add.addEventListener('click', () => {
        if (!state?.instance || sending || pending) return;
        pending = {route: '/api/queue/add',
          body: {instance: state.instance, requestId: crypto.randomUUID(), songId: song.id}};
        void start();
      });
      songButtons.push({button, add, id: song.id});
      const actions = document.createElement('div');
      actions.className = 'run-controls';
      actions.append(button, add);
      row.append(detail, actions);
      elements.catalog.append(row);
    }
  }
  for (const {button, add, id} of songButtons) {
    button.disabled = state?.phase !== 'ready' || state.queue.length > 0 || sending || Boolean(pending);
    const queued = state?.queue.some(turn => turn.song.id === id && turn.phase !== 'stale');
    add.textContent = queued ? 'En cola' : 'Añadir a la cola';
    add.disabled = !state?.instance || sending || Boolean(pending) || queued;
  }
  elements.empty.hidden = Boolean(state?.catalogRevision) || catalog.length > 0;
  renderQueue();
  const auto = state?.autoplay;
  elements.autoplay.checked = Boolean(auto?.enabled);
  elements.autoplay.disabled = !auto || state.phase === 'offline' || togglingAuto;
  renderCountdown(elements['auto-countdown'], auto);
  elements['auto-issue'].textContent = auto?.issue
    ? 'Se detuvo el avance automático. Comprueba KaraFlow e inicia el turno manualmente.' : '';
  elements.active.textContent = state?.active
    ? `Partida ${state.active.runId} · ${(Math.max(0, state.active.positionMs) / 1000).toFixed(1)} s`
    : 'Ninguna partida activa observada.';
  elements['run-controls'].hidden = !state?.active || !['playing', 'paused', 'resuming'].includes(state.phase);
  elements['pause-run'].textContent = state?.phase === 'paused' ? 'Reanudar' : 'Pausar';
  elements['pause-run'].disabled = elements['skip-run'].disabled = elements['cancel-run'].disabled = sending || Boolean(pending);
  elements.last.textContent = state?.last
    ? `Último cierre · Partida ${state.last.runId} · ${causes[state.last.cause] ?? state.last.cause}`
    : 'Aún no hay cierres confirmados.';
  elements.retry.hidden = !pending || sending || !state;
  elements['invite-url'].value = state?.inviteUrl ?? '';
  elements.invite.hidden = !state?.inviteUrl;
  const qr = state?.inviteQr;
  const image = elements['invite-qr'];
  elements['invite-figure'].hidden = !qr;
  if (qr && image.getAttribute('src') !== qr) image.src = qr;
  const privateQr = state?.hostMobileQr;
  const privateImage = elements['host-mobile-qr'];
  elements['host-mobile-invite'].hidden = !state?.hostMobileUrl;
  elements['host-mobile-url'].value = state?.hostMobileUrl ?? '';
  privateImage.hidden = !privateQr;
  if (privateQr && privateImage.getAttribute('src') !== privateQr) privateImage.src = privateQr;
}

function renderQueue() {
  const turns = state?.queue ?? [];
  const key = JSON.stringify([turns, state?.phase, sending, Boolean(pending)]);
  if (key === queueKey) return;
  queueKey = key;
  elements.queue.replaceChildren();
  elements['queue-empty'].hidden = turns.length > 0;
  const labels = {
    waiting: 'En espera', starting: 'Inicio sin confirmar', playing: 'Turno en curso',
    stale: 'Petición caducada. Pide la canción otra vez.',
  };
  turns.forEach((turn, index) => {
    const row = document.createElement('li');
    const info = document.createElement('div');
    info.textContent = turn.song.title + ' · ' + turn.song.variant;
    const label = document.createElement('span');
    label.textContent = labels[turn.phase];
    info.append(label);
    row.append(info);
    const canStart = turn.phase === 'waiting' && state.phase === 'ready';
    if (index === 0 && (canStart || turn.phase === 'starting')) {
      const button = document.createElement('button');
      button.type = 'button';
      button.textContent = turn.phase === 'starting' ? 'Confirmar inicio' : 'Iniciar turno';
      button.disabled = sending || Boolean(pending);
      button.addEventListener('click', () => {
        if (sending || pending) return;
        pending = {route: '/api/queue/start',
                   body: {turnId: turn.id}};
        void start();
      });
      row.append(button);
    }
    if (['waiting', 'stale'].includes(turn.phase)) {
      const remove = document.createElement('button');
      remove.type = 'button';
      remove.className = 'secondary-button';
      remove.textContent = 'Quitar';
      remove.setAttribute('aria-label', 'Quitar ' + turn.song.title);
      remove.disabled = sending || Boolean(pending);
      remove.addEventListener('click', () => {
        if (sending || pending) return;
        pending = {route: '/api/queue/remove', body: {turnId: turn.id}};
        void start();
      });
      row.append(remove);
    }
    elements.queue.append(row);
  });
}

async function start() {
  if (sending || !pending) return;
  const command = pending;
  const ending = ['skip', 'cancel'].includes(command.body.action);
  sending = true;
  startRevision += 1;
  setNotice('');
  render();
  try {
    const response = await fetch(command.route, {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify(command.body),
    });
    const data = await response.json();
    if (response.status === 503 && ['start-unconfirmed', 'stop-unconfirmed'].includes(data.code)) {
      throw new Error('unconfirmed');
    }
    pending = null;
    if (data.code === 'accepted') {
      // Hold further clicks until a fresh snapshot shows engine availability.
      state = null;
      setNotice(`Inicio aceptado · Partida ${data.runId}.`, 'ok');
    } else if (data.code === 'discarded') {
      setNotice('Petición retirada.', 'ok');
    } else if (response.ok && data.turn) {
      setNotice('Canción añadida a la cola.', 'ok');
    } else if (data.code === 'paused' || data.code === 'playing' || data.code === 'resuming') {
      setNotice(data.code === 'paused'
        ? 'Partida en pausa.'
        : data.code === 'resuming'
          ? 'Reanudando partida…'
          : 'Partida reanudada.');
    } else if (data.code === 'stopped') {
      state = null;
      setNotice(command.body.action === 'skip' ? 'Turno saltado.' : 'Turno cancelado.');
    } else {
      setNotice(formatError(data), 'error');
    }
  } catch {
    setNotice(ending
      ? 'Fin del turno sin confirmar. Puedes reenviar la misma orden.'
      : 'Orden sin confirmar. Puedes reenviar la misma orden.', 'error');
  } finally {
    sending = false;
    render();
  }
}

async function refresh() {
  if (!sending) {
    const revision = startRevision;
    try {
      const response = await fetch('/api/status');
      if (!response.ok) throw new Error('offline');
      const snapshot = await response.json();
      if (!sending && revision === startRevision) {
        if (pending?.body.instance && pending.body.instance !== snapshot.instance) {
          pending = null;
          setNotice('KaraFlow se reinició. Selecciona de nuevo la canción.', 'error');
        }
        state = snapshot;
        render();
      }
    } catch {
      if (!sending && revision === startRevision) {
        state = null;
        render();
      }
    }
  }
  setTimeout(refresh, 750);
}

elements.autoplay.addEventListener('change', async () => {
  const enabled = elements.autoplay.checked;
  togglingAuto = true;
  render();
  try {
    const response = await fetch('/api/autoplay', {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({enabled}),
    });
    if (!response.ok) throw new Error('No se pudo cambiar el modo automático');
    const data = await response.json();
    if (state?.autoplay) {
      state.autoplay = {...state.autoplay, enabled: data.enabled, next: null, seconds: null, issue: null};
    }
  } catch {
    setNotice('No se pudo cambiar el modo automático.', 'error');
  } finally {
    togglingAuto = false;
    render();
  }
});

elements.retry.addEventListener('click', start);
for (const [id, action] of [['pause-run', 'pause'], ['skip-run', 'skip'], ['cancel-run', 'cancel']]) {
  elements[id].addEventListener('click', () => {
    if (sending || pending || !state?.active || !['playing', 'paused', 'resuming'].includes(state.phase)) return;
    pending = {route: '/api/run/control', body: {instance: state.instance, runId: state.active.runId,
      action: id === 'pause-run' && state.phase === 'paused' ? 'resume' : action}};
    void start();
  });
}
void refresh();

const suggestionList = document.getElementById('suggestions-list');
const suggestionFilter = document.getElementById('suggestion-filter');
const suggestionRefresh = document.getElementById('suggestion-refresh');
const suggestionsNotice = document.getElementById('suggestions-notice');
const suggestionDate = new Intl.DateTimeFormat('es', {dateStyle: 'medium'});
let suggestions = [];

function renderSuggestions() {
  suggestionList.replaceChildren();
  const rows = suggestions.filter(song => !suggestionFilter.value || song.state === suggestionFilter.value);
  suggestionsNotice.textContent = rows.length
    ? `${rows.length} ${rows.length === 1 ? 'sugerencia' : 'sugerencias'}`
    : 'Todavía no hay sugerencias en esta vista.';
  for (const song of rows) {
    const row = document.createElement('li');
    const info = document.createElement('div');
    info.textContent = `${song.title} · ${song.artist}`;
    const detail = document.createElement('span');
    detail.textContent = `${song.votes} ${song.votes === 1 ? 'petición' : 'peticiones'} · Última el ${suggestionDate.format(new Date(song.lastSuggested))}`;
    info.append(detail);
    if (song.state === 'installed') {
      const installed = document.createElement('span');
      installed.textContent = 'Descargada';
      info.append(installed);
      row.append(info);
      suggestionList.append(row);
      continue;
    }
    const select = suggestionFilter.cloneNode(true);
    select.removeAttribute('id');
    select.options[0].remove();
    select.querySelector('[value="installed"]').remove();
    select.setAttribute('aria-label', `Estado de ${song.title} de ${song.artist}`);
    select.value = song.state;
    select.addEventListener('change', () => void reviewSuggestion(song, select));
    row.append(info, select);
    if (song.downloadable && song.state !== 'dismissed') {
      const approve = document.createElement('button');
      approve.type = 'button';
      approve.textContent = 'Aprobar y descargar';
      approve.addEventListener('click', () => void approveSuggestion(song, approve, select));
      row.append(approve);
    }
    suggestionList.append(row);
  }
}

async function approveSuggestion(song, button, select) {
  button.disabled = select.disabled = true;
  button.textContent = 'Descargando…';
  try {
    const response = await fetch('/api/song-requests/approve', {
      method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({id: song.id}),
    });
    const data = await response.json();
    if (!response.ok) {
      suggestionsNotice.textContent = data.code === 'downloaded-status-unavailable'
        ? 'La canción se guardó, pero no se pudo actualizar la solicitud.'
        : (sourceErrors[data.code] ?? 'No se pudo completar la descarga.');
      return;
    }
    song.state = 'installed';
    renderSuggestions();
    suggestionsNotice.textContent = 'Canción descargada. El catálogo se actualizará entre partidas.';
  } catch {
    suggestionsNotice.textContent = 'No se pudo confirmar la descarga.';
  } finally {
    button.disabled = select.disabled = false;
    button.textContent = 'Aprobar y descargar';
  }
}

async function reviewSuggestion(song, select) {
  select.disabled = true;
  const state = select.value;
  try {
    const response = await fetch('/api/suggestions/review', {
      method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({id: song.id, state}),
    });
    if (!response.ok) throw new Error('unavailable');
    song.state = state;
    if (suggestionFilter.value && suggestionFilter.value !== state) renderSuggestions();
    suggestionsNotice.textContent = `Estado guardado para ${song.title}.`;
  } catch {
    select.value = song.state;
    suggestionsNotice.textContent = 'No se pudo guardar el estado.';
  } finally {
    select.disabled = false;
  }
}

async function loadSuggestions() {
  suggestionRefresh.disabled = true;
  try {
    const response = await fetch('/api/suggestions');
    if (!response.ok) throw new Error('unavailable');
    ({suggestions} = await response.json());
    renderSuggestions();
  } catch {
    suggestionsNotice.textContent = 'No se pudieron cargar las sugerencias.';
  } finally {
    suggestionRefresh.disabled = false;
  }
}

suggestionFilter.addEventListener('change', renderSuggestions);
suggestionRefresh.addEventListener('click', loadSuggestions);
document.getElementById('open-suggestions').addEventListener('click', loadSuggestions);
void loadSuggestions();
