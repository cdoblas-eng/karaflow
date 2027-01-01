// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

use crate::{
    catalog::{self, Search, Song},
    engine::{End, Engine, Navigation, RunAction, Snapshot, Start},
};
use base64::{Engine as _, engine::general_purpose::URL_SAFE_NO_PAD};
use rand::{RngCore, rngs::OsRng};
use serde::Serialize;
use serde_json::{Value, json};
use std::collections::{HashMap, VecDeque};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};
use subtle::ConstantTimeEq;

pub type Reply = (u16, Value);
const LOBBY_WAIT: Duration = Duration::from_secs(15);
const EMPTY_LOBBY_WAIT: Duration = Duration::from_secs(3);
const MAX_GUESTS: usize = 32;
const MAX_SESSION_REQUESTS: usize = 128;
const MAX_QUEUED_TURNS: usize = 30;
const MAX_TURNS_PER_GUEST: usize = 4;

pub fn code(status: u16, error: &str) -> Reply {
    (status, json!({"code": error}))
}

fn limit_error(error: &str, limit: usize) -> Reply {
    (429, json!({"code": error, "limit": limit}))
}

fn secret<const N: usize>() -> [u8; N] {
    let mut buffer = [0; N];
    OsRng.fill_bytes(&mut buffer);
    buffer
}

pub fn token() -> String {
    URL_SAFE_NO_PAD.encode(secret::<24>())
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct Turn {
    id: String,
    #[serde(skip)]
    guest: String,
    #[serde(skip)]
    instance: String,
    song: Song,
    phase: String,
    run_id: u64,
}

struct Advance {
    turn: String,
    instance: String,
    end: Option<End>,
    expires: Instant,
    deadline: Option<Instant>,
    wait: Duration,
}

struct CatalogReload {
    requested_revision: Option<String>,
    retry_at: Instant,
}

pub struct Room {
    engine: Engine,
    snapshot: Option<Snapshot>,
    last_read: Option<Instant>,
    invite: String,
    invite_url: Option<String>,
    guests: HashMap<String, Option<Instant>>,
    last_song_request: HashMap<String, Instant>,
    requests: HashMap<(String, String), String>,
    turns: HashMap<String, Turn>,
    queue: VecDeque<String>,
    last_turn: Option<String>,
    direct_run: Option<(String, u64)>,
    auto_enabled: bool,
    advance: Option<Advance>,
    auto_issue: Option<String>,
    catalog_reload: Option<CatalogReload>,
}

impl Room {
    pub fn new(engine: Engine, guest_origin: Option<String>) -> Self {
        let invite = token();
        let invite_url = guest_origin.map(|origin| format!("{origin}/#{invite}"));
        Self {
            engine,
            snapshot: None,
            last_read: None,
            invite,
            invite_url,
            guests: HashMap::new(),
            last_song_request: HashMap::new(),
            requests: HashMap::new(),
            turns: HashMap::new(),
            queue: VecDeque::new(),
            last_turn: None,
            direct_run: None,
            auto_enabled: false,
            advance: None,
            auto_issue: None,
            catalog_reload: None,
        }
    }

    pub fn invite_url(&self) -> Option<&str> {
        self.invite_url.as_deref()
    }

    pub fn join(&mut self, invite: &str) -> Reply {
        if !bool::from(self.invite.as_bytes().ct_eq(invite.as_bytes())) {
            return code(403, "invalid-invite");
        }
        if self.guests.len() >= MAX_GUESTS {
            return limit_error("guest-limit", MAX_GUESTS);
        }
        let token = token();
        self.guests.insert(token.clone(), None);
        (201, json!({ "token": token }))
    }

    pub fn is_guest(&self, token: &str) -> bool {
        self.guests.contains_key(token)
    }

    pub fn allow_song_request(&mut self, guest: &str) -> bool {
        let now = Instant::now();
        if self
            .last_song_request
            .get(guest)
            .is_some_and(|last| now.duration_since(*last) < Duration::from_secs(1))
        {
            return false;
        }
        self.last_song_request.insert(guest.to_owned(), now);
        true
    }

    fn refresh(&mut self, force: bool) -> Option<Snapshot> {
        if force
            || self
                .last_read
                .is_none_or(|last| last.elapsed() >= Duration::from_millis(500))
        {
            self.snapshot = self.engine.status().ok();
            self.last_read = Some(Instant::now());
        }
        let snapshot = self.snapshot.clone();
        if let Some(state) = &snapshot {
            self.reconcile(state);
        } else if self.advance.is_some() {
            self.stop_advance(Some("engine-unavailable"));
        }
        snapshot
    }

    fn reconcile(&mut self, state: &Snapshot) {
        let mut closed = None;
        for id in self.queue.clone() {
            let turn = self.turns.get_mut(&id).unwrap();
            let cause = if turn.instance != state.instance {
                if matches!(turn.phase.as_str(), "playing" | "starting") {
                    Some("interrupted")
                } else {
                    turn.phase = "stale".into();
                    None
                }
            } else if turn.phase == "playing" {
                match &state.last {
                    Some(last) if last.run_id == turn.run_id => {
                        if matches!(last.cause.as_str(), "natural" | "skipped") {
                            closed = Some(last.clone());
                        }
                        Some(last.cause.as_str())
                    }
                    Some(last) if last.run_id > turn.run_id => Some("unknown"),
                    _ => None,
                }
            } else {
                if turn.phase == "waiting"
                    && !state.catalog.iter().any(|song| song.id == turn.song.id)
                {
                    turn.phase = "stale".into();
                }
                None
            };
            if let Some(cause) = cause {
                self.finish(&id, cause);
            }
        }
        if let Some(plan) = &self.advance
            && self
                .head()
                .is_none_or(|turn| turn.id != plan.turn || turn.phase != "waiting")
        {
            self.stop_advance(Some("state-changed"));
        }
        if let Some((instance, run_id)) = &self.direct_run {
            let ended = state
                .last
                .as_ref()
                .is_some_and(|last| last.run_id >= *run_id);
            if state.instance != *instance || ended {
                if state.instance == *instance
                    && state.last.as_ref().is_some_and(|last| {
                        last.run_id == *run_id
                            && matches!(last.cause.as_str(), "natural" | "skipped")
                    })
                {
                    closed = state.last.clone();
                }
                self.direct_run = None;
            }
        }
        if let Some(end) = closed
            && (self.auto_enabled || end.cause == "skipped")
        {
            self.arm_advance(state, LOBBY_WAIT);
        }
    }

    fn head(&self) -> Option<&Turn> {
        self.queue.front().and_then(|id| self.turns.get(id))
    }

    fn finish(&mut self, id: &str, phase: &str) {
        self.turns.get_mut(id).unwrap().phase = phase.to_owned();
        self.queue.retain(|entry| entry != id);
        self.last_turn = Some(id.to_owned());
    }

    fn stop_advance(&mut self, reason: Option<&str>) {
        self.advance = None;
        self.auto_issue = reason.map(str::to_owned);
    }

    fn arm_advance(&mut self, state: &Snapshot, wait: Duration) {
        let Some(head) = self.head().filter(|turn| turn.phase == "waiting") else {
            return;
        };
        self.advance = Some(Advance {
            turn: head.id.clone(),
            instance: state.instance.clone(),
            end: state.last.clone(),
            expires: Instant::now() + Duration::from_secs(18),
            deadline: None,
            wait,
        });
        self.auto_issue = None;
    }

    pub fn set_auto(&mut self, enabled: bool) -> Reply {
        let state = self.refresh(false);
        if self.auto_enabled != enabled {
            self.auto_enabled = enabled;
            self.stop_advance(None);
            if enabled
                && let Some(state) =
                    state.filter(|state| state.in_lobby() && state.active.is_none())
            {
                self.arm_advance(&state, LOBBY_WAIT);
            }
        }
        (200, json!({"enabled": enabled}))
    }

    pub fn tick(&mut self) {
        self.tick_catalog_reload();
        if self.advance.is_none()
            && !(self.auto_enabled
                && (self.direct_run.is_some()
                    || self.head().is_some_and(|turn| turn.phase == "playing")))
        {
            return;
        }
        let Some(state) = self.refresh(false) else {
            return;
        };
        let Some(plan) = &mut self.advance else {
            return;
        };
        if state.instance != plan.instance || state.active.is_some() || state.last != plan.end {
            self.stop_advance(Some("state-changed"));
            return;
        }
        let now = Instant::now();
        if now >= plan.expires {
            self.stop_advance(Some("selector-unavailable"));
            return;
        }
        let in_lobby = state.in_lobby();
        match plan.deadline {
            None if in_lobby => {
                let deadline = now + plan.wait;
                plan.deadline = Some(deadline);
                plan.expires = deadline + Duration::from_secs(3);
            }
            Some(_) if !in_lobby => self.stop_advance(Some("state-changed")),
            Some(deadline) if now >= deadline => {
                let turn = plan.turn.clone();
                self.stop_advance(None);
                let (_, response) = self.start_turn(&turn);
                if let Some(reason) = response["code"].as_str().filter(|code| *code != "accepted") {
                    self.stop_advance(Some(reason));
                }
            }
            _ => {}
        }
    }

    pub fn schedule_catalog_reload(&mut self) {
        self.catalog_reload = Some(CatalogReload {
            requested_revision: None,
            retry_at: Instant::now(),
        });
    }

    pub fn catalog_reload_pending(&self) -> bool {
        self.catalog_reload.is_some()
    }

    fn tick_catalog_reload(&mut self) {
        if self.catalog_reload.is_none() {
            return;
        }
        let Some(state) = self.refresh(false) else {
            return;
        };
        let Some(revision) = state.catalog_revision else {
            return;
        };
        let reload = self.catalog_reload.as_mut().unwrap();
        if reload
            .requested_revision
            .as_ref()
            .is_some_and(|previous| *previous != revision)
        {
            self.catalog_reload = None;
            return;
        }
        if self.advance.is_some()
            || state.active.is_some()
            || !matches!(state.phase.as_str(), "home" | "ready" | "unavailable")
            || Instant::now() < reload.retry_at
        {
            return;
        }
        reload.retry_at = Instant::now() + Duration::from_secs(2);
        if self.engine.request_reload(&state.instance).unwrap_or(false) {
            reload.requested_revision = Some(revision);
        }
    }

    fn remaining_ms(&self) -> Option<u64> {
        self.advance.as_ref()?.deadline.map(|deadline| {
            deadline
                .saturating_duration_since(Instant::now())
                .as_millis() as u64
        })
    }

    fn seconds(&self) -> Option<u64> {
        self.advance.as_ref()?.deadline.map(|deadline| {
            deadline
                .saturating_duration_since(Instant::now())
                .as_millis()
                .div_ceil(1000) as u64
        })
    }

    pub fn status(&mut self, host: bool) -> Reply {
        let state = self.refresh(false);
        if state.is_none() && self.invite_url.is_none() {
            return code(503, "engine-unavailable");
        }
        let mut data = state
            .as_ref()
            .map(|state| serde_json::to_value(state).unwrap())
            .unwrap_or_else(
                || json!({"instance": null, "phase": "offline", "active": null, "last": null}),
            );
        data["catalog"] = match &state {
            Some(state) if state.catalog_revision.is_none() => json!(state.catalog),
            Some(state) => {
                data["catalogCount"] = json!(state.catalog.len());
                json!([])
            }
            None => json!([]),
        };
        data["queue"] = json!(
            self.queue
                .iter()
                .map(|id| &self.turns[id])
                .collect::<Vec<_>>()
        );
        if let Some(state) = &state
            && let Some(run) = &state.active
        {
            data["activeSong"] = json!(state.catalog.iter().find(|song| song.id == run.song_id));
        }
        data["lastTurn"] = json!(self.last_turn.as_ref().map(|id| &self.turns[id]));
        data["autoplay"] = json!({"enabled": self.auto_enabled, "seconds": self.seconds(),
            "next": self.advance.as_ref().and_then(|_| self.head()).map(|turn| &turn.song)});
        if host {
            data["autoplay"]["issue"] = json!(self.auto_issue);
            data["catalogReloadPending"] = json!(self.catalog_reload.is_some());
            if let Some(url) = self.invite_url() {
                data["inviteUrl"] = json!(url);
            }
        }
        (200, data)
    }

    pub fn search(&mut self, search: &Search) -> Reply {
        let Some(state) = self.refresh(false) else {
            return code(503, "engine-unavailable");
        };
        let size = search.page_size.unwrap_or(catalog::DEFAULT_PAGE_SIZE);
        let mut page = catalog::search(&state.catalog, search, size);
        page["instance"] = json!(state.instance);
        page["catalogRevision"] = json!(state.catalog_revision);
        (200, page)
    }

    pub fn enqueue(
        &mut self,
        guest: Option<&str>,
        request: &str,
        instance: &str,
        song: &str,
    ) -> Reply {
        let owner = guest.unwrap_or_default();
        let key = (owner.to_owned(), request.to_owned());
        if let Some(id) = self.requests.get(&key) {
            let turn = &self.turns[id];
            if turn.instance != instance || turn.song.id != song {
                return code(409, "conflict");
            }
            return (200, json!({"turn": turn}));
        }
        if let Some(turn) = self.queue.iter().map(|id| &self.turns[id]).find(|turn| {
            turn.instance == instance
                && turn.song.id == song
                && matches!(turn.phase.as_str(), "waiting" | "starting" | "playing")
        }) {
            return (409, json!({"code": "already-queued", "turn": turn}));
        }
        if let Some(guest) = guest {
            let Some(last) = self.guests.get_mut(guest) else {
                return code(401, "guest-required");
            };
            if last.is_some_and(|sent| sent.elapsed() < Duration::from_millis(350)) {
                return code(429, "slow-down");
            }
            *last = Some(Instant::now());
        }
        if self.requests.len() >= MAX_SESSION_REQUESTS {
            return limit_error("session-request-limit", MAX_SESSION_REQUESTS);
        }
        if let Some(guest) = guest
            && self
                .queue
                .iter()
                .filter(|id| self.turns[*id].guest == guest)
                .count()
                >= MAX_TURNS_PER_GUEST
        {
            return limit_error("guest-queue-limit", MAX_TURNS_PER_GUEST);
        }
        if self.queue.len() >= MAX_QUEUED_TURNS {
            return limit_error("queue-limit", MAX_QUEUED_TURNS);
        }
        let Some(state) = self.refresh(true) else {
            return code(503, "engine-unavailable");
        };
        if state.instance != instance {
            return code(409, "stale-instance");
        }
        let Some(song) = state.catalog.iter().find(|row| row.id == song) else {
            return code(404, "invalid-id");
        };
        let ended = state
            .last
            .as_ref()
            .is_some_and(|last| matches!(last.cause.as_str(), "natural" | "skipped"));
        let wake_lobby = self.queue.is_empty()
            && self.auto_enabled
            && state.active.is_none()
            && (state.last.is_none() || ended)
            && (state.in_lobby()
                || (ended && matches!(state.phase.as_str(), "results" | "transition")));
        let id = hex::encode(secret::<16>());
        let turn = Turn {
            id: id.clone(),
            guest: owner.to_owned(),
            instance: instance.to_owned(),
            song: song.clone(),
            phase: "waiting".into(),
            run_id: 0,
        };
        let response = json!({"turn": turn});
        self.turns.insert(id.clone(), turn);
        self.requests.insert(key, id.clone());
        self.queue.push_back(id);
        if wake_lobby {
            let wait = if state.in_lobby() {
                EMPTY_LOBBY_WAIT
            } else {
                LOBBY_WAIT
            };
            self.arm_advance(&state, wait);
        }
        (201, response)
    }

    pub fn start_turn(&mut self, turn_id: &str) -> Reply {
        let state = self.refresh(true);
        let turn = self.turns.get(turn_id);
        if turn.is_some_and(|turn| turn.run_id != 0) {
            return (
                200,
                json!({"code": "accepted", "runId": turn.unwrap().run_id}),
            );
        }
        let Some(turn) = turn.filter(|turn| self.queue.front() == Some(&turn.id)) else {
            return code(409, "not-head");
        };
        let Some(state) = state else {
            return code(
                503,
                if turn.phase == "starting" {
                    "start-unconfirmed"
                } else {
                    "engine-unavailable"
                },
            );
        };
        if turn.phase == "stale" {
            return code(409, "stale-turn");
        }
        if turn.phase == "waiting" && state.phase != "ready" {
            return code(409, "not-ready");
        }
        self.stop_advance(None);
        let turn = self.turns.get_mut(turn_id).unwrap();
        turn.phase = "starting".into();
        let Ok(start) = self.engine.start(&turn.id, &turn.song.id, &turn.instance) else {
            return code(503, "start-unconfirmed");
        };
        self.last_read = None;
        turn.phase = match start.code.as_str() {
            "accepted" => {
                turn.run_id = start.run_id;
                "playing"
            }
            "invalid-id" | "stale-instance" => "stale",
            _ => "waiting",
        }
        .into();
        start_reply(start)
    }

    pub fn direct_start(&mut self, request: &str, song: &str, instance: &str) -> Reply {
        let state = self.refresh(false);
        if !self.queue.is_empty() {
            return code(409, "queue-first");
        }
        let result = self.engine.start(request, song, instance);
        self.last_read = None;
        let Ok(start) = result else {
            return code(503, "start-unconfirmed");
        };
        let last = state
            .filter(|state| state.instance == instance)
            .and_then(|state| state.last);
        if start.code == "accepted" && last.is_none_or(|last| start.run_id > last.run_id) {
            self.direct_run = Some((instance.to_owned(), start.run_id));
        }
        start_reply(start)
    }

    pub fn control_run(&mut self, run_id: u64, instance: &str, action: RunAction) -> Reply {
        let result = self.engine.control_run(run_id, instance, action);
        self.last_read = None;
        match result {
            Ok(stop) => {
                if matches!(action, RunAction::Skip) && stop.code == "stopped" {
                    self.refresh(true);
                }
                start_reply(stop)
            }
            Err(_) => code(503, "stop-unconfirmed"),
        }
    }

    pub fn navigate(&mut self, action: Navigation, instance: &str) -> Reply {
        let result = self.engine.navigate(action, instance);
        self.last_read = None;
        match result {
            Ok(reply) => start_reply(reply),
            Err(_) => code(503, "engine-unavailable"),
        }
    }

    pub fn discard(&mut self, id: &str) -> Reply {
        self.refresh(false);
        if self
            .head()
            .is_none_or(|turn| turn.id != id || turn.phase != "stale")
        {
            return code(409, "not-stale");
        }
        self.finish(id, "discarded");
        code(200, "discarded")
    }

    pub fn remove(&mut self, id: &str) -> Reply {
        let state = self.refresh(false);
        let Some(turn) = self.turns.get_mut(id) else {
            return code(404, "not-found");
        };
        if turn.phase == "discarded" {
            return code(200, "discarded");
        }
        if !matches!(turn.phase.as_str(), "waiting" | "stale") {
            return code(409, "turn-in-progress");
        }
        turn.phase = "discarded".into();
        self.queue.retain(|entry| entry != id);
        if let Some(plan) = self.advance.take_if(|plan| plan.turn == id) {
            self.stop_advance(None);
            if let Some(state) = state {
                self.arm_advance(&state, plan.wait);
            }
        }
        code(200, "discarded")
    }

    pub fn reorder(&mut self, first: &str, second: &str) -> Reply {
        let state = self.refresh(false);
        let Some(first_index) = self.queue.iter().position(|id| id == first) else {
            return code(404, "not-found");
        };
        let Some(second_index) = self.queue.iter().position(|id| id == second) else {
            return code(404, "not-found");
        };
        if self.turns[first].phase != "waiting" || self.turns[second].phase != "waiting" {
            return code(409, "turn-in-progress");
        }
        if first_index + 1 == second_index {
            return code(200, "reordered");
        }
        if second_index + 1 != first_index {
            return code(409, "queue-changed");
        }
        self.queue.swap(first_index, second_index);
        if second_index == 0
            && let Some(plan) = self.advance.take()
        {
            self.stop_advance(None);
            if let Some(state) = state {
                self.arm_advance(&state, plan.wait);
            }
        }
        code(200, "reordered")
    }

    pub fn lobby(&mut self, qr: &str) -> Value {
        let state = self.refresh(false);
        let rows: Vec<_> = self
            .queue
            .iter()
            .map(|id| &self.turns[id])
            .filter(|turn| matches!(turn.phase.as_str(), "waiting" | "starting"))
            .take(5)
            .map(|turn| {
                let short = |value: &str| value.chars().take(240).collect::<String>();
                json!({"title": short(&turn.song.title), "artist": short(&turn.song.artist),
                       "variant": short(&turn.song.variant)})
            })
            .collect();
        let idle = state
            .as_ref()
            .filter(|state| state.active.is_none() && self.queue.is_empty())
            .and_then(|state| state.last.as_ref())
            .filter(|last: &&End| last.cause == "natural")
            .map(|last| last.run_id)
            .unwrap_or_default();
        let seconds = self.seconds().map(|seconds| seconds as i64).unwrap_or(-1);
        let remaining_ms = self.remaining_ms().map(|ms| ms as i64).unwrap_or(-1);
        let total = self.advance.as_ref().map_or(LOBBY_WAIT, |plan| plan.wait);
        let until = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs()
            + 6;
        json!({"countdown": seconds, "countdownMs": remaining_ms, "countdownTotal": total.as_secs(), "until": until, "idleRun": idle, "online": state.is_some(),
               "queueEmpty": self.queue.is_empty(), "qr": qr, "rows": rows})
    }
}

fn start_reply(start: Start) -> Reply {
    if start.code == "stale-instance" {
        return (409, json!({"code": start.code, "instance": start.instance}));
    }
    (
        start.status,
        json!({"code": start.code, "runId": start.run_id, "instance": start.instance}),
    )
}
