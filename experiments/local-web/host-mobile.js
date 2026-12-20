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
};
const controls = ['prepare', 'confirm', 'lobby', 'start'];
const fragment = location.hash.slice(1);
if (/^[A-Za-z0-9_-]{32}$/.test(fragment)) {
  sessionStorage.setItem('karaflow-mobile-host', fragment);
  history.replaceState(null, '', '/');
}
let token = sessionStorage.getItem('karaflow-mobile-host');
let state;
let sending = false;
let revision = 0;
const auth = () => ({Authorization: 'Bearer ' + token});

function render() {
  $('controls').hidden = !state;
  if (!state) return;
  const queue = state.queue;
  const first = queue[0];
  const running = first?.phase === 'playing';
  $('phase').textContent = state.screen === 'lobby' ? 'Sala de espera en la tele.' : phases[state.phase] ?? 'KaraFlow está ocupado.';
  $('turn-label').textContent = running ? 'En reproducción' : 'Siguiente turno';
  $('song-title').textContent = first?.song.title ?? 'Cola vacía';
  $('song-artist').textContent = first?.song.artist ?? '';
  $('prepare').hidden = state.phase !== 'home';
  $('confirm').hidden = state.phase !== 'players';
  $('lobby').hidden = state.phase !== 'ready' || state.screen === 'lobby';
  $('start').hidden = state.phase !== 'ready' || state.screen !== 'lobby'
    || !['waiting', 'starting'].includes(first?.phase);
  $('start').textContent = first?.phase === 'starting' ? 'Confirmar inicio' : 'Iniciar turno';
  for (const id of controls) $(id).disabled = sending;
  $('queue').replaceChildren(...queue.map(turn => {
    const row = document.createElement('li');
    const name = document.createElement('strong');
    const detail = document.createElement('small');
    name.textContent = turn.song.title;
    detail.textContent = [turn.song.artist, turn.song.variant].filter(Boolean).join(' · ');
    row.append(name, detail);
    return row;
  }));
  $('empty').hidden = queue.length > 0;
  $('queue-title').textContent = queue.length ? `Cola · ${queue.length}` : 'Cola';
}

async function refresh() {
  if (!token || sending) return;
  const observed = revision;
  try {
    const response = await fetch('/api/status', {headers: auth()});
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
    $('phase').textContent = 'Sin conexión con KaraFlow. Comprueba la Wi‑Fi.';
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
  $(id).addEventListener('click', () => void send('/api/session/navigate', {instance: state?.instance, action}));
}
$('start').addEventListener('click', () => void send('/api/queue/start', {turnId: state?.queue[0]?.id}));
if (token) {
  void refresh();
  setInterval(refresh, 800);
} else {
  $('phase').textContent = 'Escanea el QR privado en el panel del Mac.';
}
