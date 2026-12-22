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
  'queue-limit': 'La cola alcanzó su límite.',
  'turn-in-progress': 'Ese turno ya está en curso.',
  'queue-changed': 'La cola cambió. Vuelve a elegir la posición.',
};
const controls = ['prepare', 'confirm', 'lobby', 'start', 'pause', 'skip', 'stop', 'autoplay'];
const fragment = location.hash.slice(1);
if (/^[A-Za-z0-9_-]{32}$/.test(fragment)) {
  sessionStorage.setItem('karaflow-mobile-host', fragment);
  history.replaceState(null, '', location.pathname);
}
let token = sessionStorage.getItem('karaflow-mobile-host');
let state;
let sending = false;
let revision = 0;
let queueKey;
let catalogKey;
const auth = () => ({Authorization: 'Bearer ' + token});
const search = new CatalogSearch(route => fetch(route.slice(1), {headers: auth()}), render);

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
  $('playback').hidden = !running || !['playing', 'paused'].includes(state.phase);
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

async function refresh() {
  if (!token || sending) return;
  const observed = revision;
  try {
    const response = await fetch('api/status', {headers: auth()});
    const snapshot = await response.json();
    if (revision !== observed) return;
    if (response.status === 401) {
      sessionStorage.removeItem('karaflow-mobile-host');
      token = null;
      state = null;
      $('phase').textContent = 'Escanea el QR privado vigente en el panel del Mac.';
    } else if (response.ok) {
      state = snapshot;
    } else {
      throw new Error('unavailable');
    }
    render();
  } catch {
    if (revision !== observed) return;
    state = null;
    $('phase').textContent = 'Sin conexión con KaraFlow. Comprueba que esté abierto en el Mac.';
    render();
  }
}

async function send(route, body) {
  if (sending || !state) return;
  revision += 1;
  sending = true;
  render();
  try {
    const response = await fetch(route, {
      method: 'POST',
      headers: {...auth(), 'Content-Type': 'application/json'},
      body: JSON.stringify(body),
    });
    const data = await response.json();
    $('feedback').textContent = response.ok ? '' : issues[data.code] ?? 'No se pudo completar la orden.';
  } catch {
    $('feedback').textContent = 'No se pudo confirmar la orden.';
  } finally {
    sending = false;
    await refresh();
  }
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
if (token) {
  void refresh();
  setInterval(refresh, 800);
} else {
  $('phase').textContent = 'Escanea el QR privado en el panel del Mac.';
}
