// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

use crate::{
    catalog::{self, Search},
    engine::{Navigation, RunAction, is_hex},
    room::{Reply, Room, code},
    song_sources::{Request as SongSourceRequest, Sources},
    suggestions::{Package, Review, Store, Suggestion},
};
use axum::{
    Json, Router,
    body::{Body, to_bytes},
    extract::{Request, State},
    http::{HeaderMap, HeaderValue, StatusCode, header},
    middleware::{self, Next},
    response::{IntoResponse, Response},
    routing::{get, post},
};
use percent_encoding::percent_decode_str;
use serde::{Deserialize, de::DeserializeOwned};
use std::{
    collections::HashSet,
    sync::{Arc, Mutex},
    time::Duration,
};
use subtle::ConstantTimeEq;

pub struct Qr {
    pub name: String,
    pub png: Vec<u8>,
}

pub struct PrivateInvite {
    pub url: String,
    pub qr: Option<Qr>,
}

#[derive(Clone)]
pub struct Site {
    pub host: bool,
    pub authority: String,
    pub https: bool,
    pub room: Arc<Mutex<Room>>,
    pub qr: Option<Arc<Qr>>,
    pub suggestions: Arc<Store>,
    pub song_sources: Option<Arc<Sources>>,
    pub remote_token: Option<Arc<str>>,
    pub private_invite: Option<Arc<PrivateInvite>>,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Join {
    invite: serde_json::Value,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Order {
    instance: String,
    request_id: String,
    song_id: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Turn {
    turn_id: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct QueueOrder {
    first_id: String,
    second_id: String,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Auto {
    enabled: bool,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Stop {
    instance: String,
    run_id: u64,
    action: RunAction,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Navigate {
    instance: String,
    action: Navigation,
}

#[derive(Deserialize)]
#[serde(tag = "action", rename_all = "lowercase", deny_unknown_fields)]
enum GuestSongRequest {
    Search { source: String, q: String },
    Recommend { source: String, song: String },
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct ApproveSongRequest {
    id: i64,
}

pub fn router(site: Site) -> Router {
    let mut routes = Router::new()
        .route("/", get(asset))
        .route("/app.js", get(asset))
        .route("/song-sources.js", get(asset))
        .route("/guest.js", get(asset))
        .route("/catalog.js", get(asset))
        .route("/style.css", get(asset))
        .route("/guest.css", get(asset))
        .route("/host-mobile.js", get(asset))
        .route("/host-mobile.css", get(asset))
        .route("/favicon.png", get(asset))
        .route("/apple-touch-icon.png", get(asset))
        .route("/plus-jakarta-sans-400.woff2", get(asset))
        .route("/plus-jakarta-sans-600.woff2", get(asset))
        .route("/plus-jakarta-sans-700.woff2", get(asset))
        .route("/api/status", get(get_api))
        .route("/api/catalog", get(get_api))
        .route("/api/song-sources", get(get_api).post(post_api))
        .route("/api/song-requests", get(get_api).post(post_api))
        .route("/api/song-requests/approve", post(post_api))
        .route("/api/suggestions", get(get_api).post(post_api))
        .route("/api/suggestions/review", post(post_api))
        .route("/api/join", post(post_api))
        .route("/api/queue", post(post_api))
        .route("/api/start", post(post_api))
        .route("/api/run/stop", post(post_api))
        .route("/api/run/control", post(post_api))
        .route("/api/session/navigate", post(post_api))
        .route("/api/queue/start", post(post_api))
        .route("/api/queue/discard", post(post_api))
        .route("/api/queue/add", post(post_api))
        .route("/api/queue/remove", post(post_api))
        .route("/api/queue/reorder", post(post_api))
        .route("/api/autoplay", post(post_api));
    if site.host
        && let Some(qr) = &site.qr
    {
        routes = routes.route(&format!("/{}", qr.name), get(asset));
    }
    if let Some(qr) = site
        .private_invite
        .as_ref()
        .and_then(|invite| invite.qr.as_ref())
    {
        routes = routes.route(&format!("/{}", qr.name), get(asset));
    }
    routes
        .fallback(|| async { respond(code(404, "not-found")) })
        .layer(middleware::from_fn_with_state(site.clone(), validate))
        .with_state(site)
}

async fn validate(State(site): State<Site>, request: Request, next: Next) -> Response {
    let mut response = if !one_header(request.headers(), header::HOST, &site.authority) {
        respond(code(400, "invalid-host"))
    } else if let Some(secret) = &site.remote_token {
        match request.uri().path() {
            "/"
            | "/host-mobile.js"
            | "/host-mobile.css"
            | "/catalog.js"
            | "/favicon.png"
            | "/apple-touch-icon.png"
            | "/plus-jakarta-sans-400.woff2"
            | "/plus-jakarta-sans-600.woff2"
            | "/plus-jakarta-sans-700.woff2" => next.run(request).await,
            "/api/status"
            | "/api/catalog"
            | "/api/song-sources"
            | "/api/session/navigate"
            | "/api/queue/start"
            | "/api/queue/add"
            | "/api/queue/remove"
            | "/api/queue/reorder"
            | "/api/run/control"
            | "/api/autoplay" => {
                if bearer(request.headers())
                    .is_some_and(|token| bool::from(token.as_bytes().ct_eq(secret.as_bytes())))
                {
                    next.run(request).await
                } else {
                    respond(code(401, "host-required"))
                }
            }
            _ => respond(code(404, "not-found")),
        }
    } else {
        next.run(request).await
    };
    let headers = response.headers_mut();
    headers.insert(header::CACHE_CONTROL, HeaderValue::from_static("no-store"));
    headers.insert(
        header::X_CONTENT_TYPE_OPTIONS,
        HeaderValue::from_static("nosniff"),
    );
    headers.insert(
        header::CONTENT_SECURITY_POLICY,
        HeaderValue::from_static(
            "default-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'",
        ),
    );
    response
}

fn one_header(headers: &HeaderMap, name: header::HeaderName, expected: &str) -> bool {
    let mut values = headers.get_all(name).iter();
    values
        .next()
        .is_some_and(|value| value.as_bytes() == expected.as_bytes())
        && values.next().is_none()
}

async fn asset(State(site): State<Site>, request: Request) -> Response {
    let path = request.uri().path();
    let (media, bytes): (&str, &[u8]) = match path {
        "/" if site.remote_token.is_some() => (
            "text/html; charset=utf-8",
            include_bytes!("../../host-mobile.html"),
        ),
        "/host-mobile.js" if site.remote_token.is_some() => (
            "text/javascript; charset=utf-8",
            include_bytes!("../../host-mobile.js"),
        ),
        "/host-mobile.css" if site.remote_token.is_some() => (
            "text/css; charset=utf-8",
            include_bytes!("../../host-mobile.css"),
        ),
        "/" if site.host => (
            "text/html; charset=utf-8",
            include_bytes!("../../index.html"),
        ),
        "/" => (
            "text/html; charset=utf-8",
            include_bytes!("../../guest.html"),
        ),
        "/app.js" if site.host => (
            "text/javascript; charset=utf-8",
            include_bytes!("../../app.js"),
        ),
        "/song-sources.js" if site.host => (
            "text/javascript; charset=utf-8",
            include_bytes!("../../song-sources.js"),
        ),
        "/guest.js" if !site.host => (
            "text/javascript; charset=utf-8",
            include_bytes!("../../guest.js"),
        ),
        "/catalog.js" => (
            "text/javascript; charset=utf-8",
            include_bytes!("../../catalog.js"),
        ),
        "/style.css" => ("text/css; charset=utf-8", include_bytes!("../../style.css")),
        "/guest.css" if !site.host => {
            ("text/css; charset=utf-8", include_bytes!("../../guest.css"))
        }
        "/favicon.png" => ("image/png", include_bytes!("../../favicon.png")),
        "/apple-touch-icon.png" => ("image/png", include_bytes!("../../apple-touch-icon.png")),
        "/plus-jakarta-sans-400.woff2" => (
            "font/woff2",
            include_bytes!("../../plus-jakarta-sans-400.woff2"),
        ),
        "/plus-jakarta-sans-600.woff2" => (
            "font/woff2",
            include_bytes!("../../plus-jakarta-sans-600.woff2"),
        ),
        "/plus-jakarta-sans-700.woff2" => (
            "font/woff2",
            include_bytes!("../../plus-jakarta-sans-700.woff2"),
        ),
        _ => match [
            site.qr.as_deref(),
            site.private_invite
                .as_ref()
                .and_then(|invite| invite.qr.as_ref()),
        ]
        .into_iter()
        .flatten()
        .find(|qr| path.strip_prefix('/') == Some(qr.name.as_str()))
        {
            Some(qr) if site.host && path.strip_prefix('/') == Some(qr.name.as_str()) => {
                ("image/png", &qr.png)
            }
            _ => return respond(code(404, "not-found")),
        },
    };
    ([(header::CONTENT_TYPE, media)], Body::from(bytes.to_vec())).into_response()
}

fn bearer(headers: &HeaderMap) -> Option<String> {
    let mut values = headers.get_all(header::AUTHORIZATION).iter();
    let value = values.next()?.to_str().ok()?.strip_prefix("Bearer ")?;
    if values.next().is_some() || value.len() != 32 || !catalog::key(value) {
        return None;
    }
    Some(value.to_owned())
}

fn search_query(query: Option<&str>) -> Option<Search> {
    let mut search = Search::default();
    let mut used = HashSet::new();
    if let Some(query) = query.filter(|query| !query.is_empty()) {
        for pair in query.split('&') {
            let (field, value) = pair.split_once('=')?;
            let decode = |value: &str| {
                percent_decode_str(&value.replace('+', " "))
                    .decode_utf8()
                    .ok()
                    .map(|value| value.into_owned())
            };
            let field = decode(field)?;
            let value = decode(value)?;
            if !used.insert(field.clone()) || used.len() > 7 {
                return None;
            }
            match field.as_str() {
                "q" if value.chars().count() <= 96 => search.query = value,
                "offset"
                    if (1..=4).contains(&value.len())
                        && value.bytes().all(|c| c.is_ascii_digit()) =>
                {
                    search.offset = value.parse().ok()?;
                    if search.offset > catalog::MAX_SONGS {
                        return None;
                    }
                }
                "pageSize"
                    if (1..=3).contains(&value.len())
                        && value.bytes().all(|c| c.is_ascii_digit()) =>
                {
                    let size: usize = value.parse().ok()?;
                    if !(catalog::MIN_PAGE_SIZE..=catalog::MAX_PAGE_SIZE).contains(&size) {
                        return None;
                    }
                    search.page_size = Some(size);
                }
                field @ ("language" | "genre" | "decade" | "format")
                    if value.chars().count() <= 120 =>
                {
                    let value = catalog::folded(value.trim());
                    match field {
                        "language" => search.language = value,
                        "genre" => search.genre = value,
                        "decade" => search.decade = value,
                        _ => search.format = value,
                    }
                }
                _ => return None,
            }
        }
    }
    Some(search)
}

async fn get_api(State(site): State<Site>, request: Request) -> Response {
    let path = request.uri().path().to_owned();
    let token = bearer(request.headers());
    let search = search_query(request.uri().query());
    blocking(move || {
        if path == "/api/song-sources" {
            return song_source_action(&site, &SongSourceRequest::Sources);
        }
        if path == "/api/suggestions" {
            return if site.host {
                database(site.suggestions.list())
            } else {
                code(403, "wrong-role")
            };
        }
        let mut room = site.room.lock().unwrap();
        if !site.host && !token.as_deref().is_some_and(|token| room.is_guest(token)) {
            return code(401, "guest-required");
        }
        if path == "/api/song-requests" {
            drop(room);
            return if site.host {
                code(403, "wrong-role")
            } else {
                site.song_sources.as_ref().map_or_else(
                    || code(404, "song-sources-unavailable"),
                    |sources| sources.run(&SongSourceRequest::Sources),
                )
            };
        }
        if path == "/api/catalog" {
            return search
                .map(|search| room.search(&search))
                .unwrap_or_else(|| code(400, "invalid-search"));
        }
        let (status, mut data) = room.status(site.host && site.remote_token.is_none());
        if status == 200 && site.host && site.remote_token.is_some() {
            data["catalogReloadPending"] = serde_json::json!(room.catalog_reload_pending());
        }
        if site.host
            && let Some(qr) = &site.qr
        {
            data["inviteQr"] = serde_json::json!(format!("/{}", qr.name));
        }
        if let Some(invite) = &site.private_invite {
            data["hostMobileUrl"] = serde_json::json!(invite.url);
            if let Some(qr) = &invite.qr {
                data["hostMobileQr"] = serde_json::json!(format!("/{}", qr.name));
            }
        }
        (status, data)
    })
    .await
}

async fn post_api(State(site): State<Site>, request: Request) -> Response {
    let path = request.uri().path().to_owned();
    let host_only = !matches!(
        path.as_str(),
        "/api/join" | "/api/queue" | "/api/suggestions" | "/api/song-requests"
    );
    if site.host != host_only {
        return respond(code(403, "wrong-role"));
    }
    let headers = request.headers();
    if !one_header(
        headers,
        header::ORIGIN,
        &format!(
            "{}://{}",
            if site.https { "https" } else { "http" },
            site.authority
        ),
    ) {
        return respond(code(403, "invalid-origin"));
    }
    let mut content = headers.get_all(header::CONTENT_TYPE).iter();
    if !content
        .next()
        .is_some_and(|value| value.as_bytes().eq_ignore_ascii_case(b"application/json"))
        || content.next().is_some()
        || headers.contains_key(header::TRANSFER_ENCODING)
    {
        return respond(code(415, "invalid-content-type"));
    }
    let mut lengths = headers.get_all(header::CONTENT_LENGTH).iter();
    let length = lengths
        .next()
        .and_then(|length| length.to_str().ok())
        .filter(|value| (1..=5).contains(&value.len()) && value.bytes().all(|c| c.is_ascii_digit()))
        .and_then(|length| length.parse::<usize>().ok());
    let Some(length) = length.filter(|_| lengths.next().is_none()) else {
        return respond(code(400, "invalid-length"));
    };
    let max = if path == "/api/suggestions" {
        2048
    } else {
        512
    };
    if length > max {
        return respond(code(413, "body-too-large"));
    }
    let token = bearer(headers);
    let Ok(Ok(bytes)) =
        tokio::time::timeout(Duration::from_secs(3), to_bytes(request.into_body(), max)).await
    else {
        return respond(code(400, "invalid-body"));
    };
    if bytes.len() != length {
        return respond(code(400, "invalid-body"));
    }
    blocking(move || dispatch(site, &path, token, &bytes)).await
}

fn dispatch(site: Site, path: &str, token: Option<String>, body: &[u8]) -> Reply {
    if path == "/api/song-sources" {
        return parse::<SongSourceRequest>(body, |request| song_source_action(&site, &request));
    }
    if path == "/api/song-requests/approve" {
        return parse::<ApproveSongRequest>(body, |request| {
            approve_song_request(&site, request.id)
        });
    }
    let mut room = site.room.lock().unwrap();
    let guest = token.as_deref().filter(|token| room.is_guest(token));
    if !site.host && path != "/api/join" && guest.is_none() {
        return code(401, "guest-required");
    }
    match path {
        "/api/join" => parse::<Join>(body, |join| {
            join.invite
                .as_str()
                .map(|invite| room.join(invite))
                .unwrap_or_else(|| code(403, "invalid-invite"))
        }),
        "/api/suggestions" => {
            drop(room);
            parse::<Suggestion>(body, |suggestion| {
                database(site.suggestions.add(suggestion, guest.unwrap()))
            })
        }
        "/api/song-requests" => {
            let guest = guest.unwrap();
            if !room.allow_song_request(guest) {
                return code(429, "slow-down");
            }
            drop(room);
            parse::<GuestSongRequest>(body, |request| guest_song_request(&site, request, guest))
        }
        "/api/suggestions/review" => {
            drop(room);
            parse::<Review>(body, |review| database(site.suggestions.review(review)))
        }
        "/api/autoplay" => parse::<Auto>(body, |auto| room.set_auto(auto.enabled)),
        "/api/session/navigate" => parse::<Navigate>(body, |request| {
            if !is_hex(&request.instance, 32) {
                return code(400, "invalid-body");
            }
            room.navigate(request.action, &request.instance)
        }),
        "/api/run/stop" | "/api/run/control" => parse::<Stop>(body, |stop| {
            if !is_hex(&stop.instance, 32) || !(1..=i32::MAX as u64).contains(&stop.run_id) {
                return code(400, "invalid-body");
            }
            room.control_run(stop.run_id, &stop.instance, stop.action)
        }),
        "/api/queue/reorder" => parse::<QueueOrder>(body, |order| {
            if order.first_id == order.second_id
                || !is_hex(&order.first_id, 32)
                || !is_hex(&order.second_id, 32)
            {
                return code(400, "invalid-body");
            }
            room.reorder(&order.first_id, &order.second_id)
        }),
        "/api/queue/start" | "/api/queue/discard" | "/api/queue/remove" => {
            parse::<Turn>(body, |turn| {
                if !is_hex(&turn.turn_id, 32) {
                    return code(400, "invalid-body");
                }
                match path {
                    "/api/queue/discard" => room.discard(&turn.turn_id),
                    "/api/queue/remove" => room.remove(&turn.turn_id),
                    _ => room.start_turn(&turn.turn_id),
                }
            })
        }
        _ => parse::<Order>(body, |order| {
            if !catalog::key(&order.request_id)
                || !catalog::key(&order.song_id)
                || !is_hex(&order.instance, 32)
            {
                return code(400, "invalid-body");
            }
            match path {
                "/api/queue" | "/api/queue/add" => {
                    room.enqueue(guest, &order.request_id, &order.instance, &order.song_id)
                }
                _ => room.direct_start(&order.request_id, &order.song_id, &order.instance),
            }
        }),
    }
}

fn guest_song_request(site: &Site, request: GuestSongRequest, guest: &str) -> Reply {
    let Some(sources) = &site.song_sources else {
        return code(404, "song-sources-unavailable");
    };
    match request {
        GuestSongRequest::Search { source, q } => {
            sources.run(&SongSourceRequest::Search { source, q })
        }
        GuestSongRequest::Recommend { source, song } => {
            let (status, data) = sources.run(&SongSourceRequest::Lookup {
                source: source.clone(),
                song: song.clone(),
            });
            if status != 200 {
                return (status, data);
            }
            let (Some(title), Some(artist)) = (data["title"].as_str(), data["artist"].as_str())
            else {
                return code(503, "source-unavailable");
            };
            database(site.suggestions.request_package(
                title.to_owned(),
                artist.to_owned(),
                Package { source, song },
                guest,
            ))
        }
    }
}

fn approve_song_request(site: &Site, id: i64) -> Reply {
    if !site.host || site.remote_token.is_some() {
        return code(403, "wrong-role");
    }
    if !(1..(1 << 53)).contains(&id) {
        return code(400, "invalid-body");
    }
    let package = match site.suggestions.package(id) {
        Ok(Some(package)) => package,
        Ok(None) => return code(404, "not-found"),
        Err(_) => return code(503, "suggestions-unavailable"),
    };
    let reply = song_source_action(
        site,
        &SongSourceRequest::Install {
            source: package.source,
            song: package.song,
        },
    );
    if reply.0 == 200 && site.suggestions.installed(id).is_err() {
        return code(503, "downloaded-status-unavailable");
    }
    reply
}

fn song_source_action(site: &Site, request: &SongSourceRequest) -> Reply {
    if !site.host || (site.remote_token.is_some() && matches!(request, SongSourceRequest::Import)) {
        return code(403, "wrong-role");
    }
    let Some(sources) = &site.song_sources else {
        return code(404, "song-sources-unavailable");
    };
    if matches!(request, SongSourceRequest::Reload) {
        site.room.lock().unwrap().schedule_catalog_reload();
        return (202, serde_json::json!({"catalogReloadPending": true}));
    }
    let (status, mut data) = sources.run(request);
    if status == 200 && request.writes_library() {
        site.room.lock().unwrap().schedule_catalog_reload();
        data["catalogReloadPending"] = true.into();
    }
    (status, data)
}

fn parse<T: DeserializeOwned>(body: &[u8], action: impl FnOnce(T) -> Reply) -> Reply {
    serde_json::from_slice(body)
        .map(action)
        .unwrap_or_else(|_| code(400, "invalid-body"))
}

fn database(reply: rusqlite::Result<Reply>) -> Reply {
    reply.unwrap_or_else(|_| code(503, "suggestions-unavailable"))
}

async fn blocking(action: impl FnOnce() -> Reply + Send + 'static) -> Response {
    respond(
        tokio::task::spawn_blocking(action)
            .await
            .unwrap_or_else(|_| code(500, "internal-error")),
    )
}

fn respond((status, data): Reply) -> Response {
    (StatusCode::from_u16(status).unwrap(), Json(data)).into_response()
}
