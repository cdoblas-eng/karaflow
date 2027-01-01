// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

use crate::catalog::{self, Song};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::{
    fs::File,
    io::{self, BufRead, BufReader, Read, Write},
    net::{Ipv4Addr, SocketAddr, TcpStream},
    path::{Path, PathBuf},
    sync::Arc,
    time::Duration,
};

const TIMEOUT: Duration = Duration::from_secs(3);

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct End {
    pub run_id: u64,
    pub cause: String,
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Run {
    pub run_id: u64,
    pub song_id: String,
    pub position_ms: i64,
}

#[derive(Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Snapshot {
    pub instance: String,
    pub phase: String,
    pub screen: Option<&'static str>,
    pub active: Option<Run>,
    pub last: Option<End>,
    #[serde(skip)]
    pub catalog: Arc<Vec<Song>>,
    pub catalog_revision: Option<String>,
}

impl Snapshot {
    pub fn in_lobby(&self) -> bool {
        self.phase == "ready" && self.screen == Some("lobby")
    }
}

pub struct Start {
    pub code: String,
    pub run_id: u64,
    pub instance: String,
    pub status: u16,
}

#[derive(Clone, Copy, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum RunAction {
    Skip,
    Cancel,
    Pause,
    Resume,
}

#[derive(Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Navigation {
    Setup,
    Confirm,
    Lobby,
}

pub struct Engine {
    profile: PathBuf,
    catalog: Option<(String, String, Arc<Vec<Song>>)>,
}

impl Engine {
    pub fn new(profile: PathBuf) -> Self {
        Self {
            profile,
            catalog: None,
        }
    }

    pub fn status(&mut self) -> io::Result<Snapshot> {
        let mut wire = Wire::open(&self.profile)?;
        let reply = wire.request("status")?;
        let [kind, phase, run, song, position, last, cause, first, second] = reply.as_slice()
        else {
            return Err(invalid());
        };
        if kind != "state" {
            return Err(invalid());
        }
        let revision = if first == "catalog" {
            if second == "-" || !catalog::key(second) {
                return Err(invalid());
            }
            Some(second.clone())
        } else {
            None
        };
        let catalog =
            if let Some(revision) = &revision {
                if let Some((_, _, rows)) = self.catalog.as_ref().filter(|(instance, cached, _)| {
                    *instance == wire.instance && cached == revision
                }) {
                    rows.clone()
                } else {
                    let rows = Arc::new(wire.catalog(revision)?);
                    self.catalog = Some((wire.instance.clone(), revision.clone(), rows.clone()));
                    rows
                }
            } else {
                Arc::new(
                    [first, second]
                        .into_iter()
                        .zip(["A · 440 Hz", "B · 660 Hz"])
                        .filter(|(id, _)| id.as_str() != "-")
                        .map(|(id, variant)| Song {
                            id: id.clone(),
                            title: "Gemelas".into(),
                            artist: "Karaflow".into(),
                            variant: variant.into(),
                            language: None,
                            genres: None,
                            decade: None,
                            format: None,
                        })
                        .collect(),
                )
            };
        let run_id = number(run)?;
        let last_id = number(last)?;
        let position_ms = number(position)?;
        Ok(Snapshot {
            instance: wire.instance,
            phase: if phase == "lobby" {
                "ready".into()
            } else {
                phase.clone()
            },
            screen: (phase == "lobby").then_some("lobby"),
            active: (run_id != 0).then(|| Run {
                run_id,
                song_id: song.clone(),
                position_ms,
            }),
            last: (last_id != 0).then(|| End {
                run_id: last_id,
                cause: cause.clone(),
            }),
            catalog,
            catalog_revision: revision,
        })
    }

    pub fn start(&self, request: &str, song: &str, instance: &str) -> io::Result<Start> {
        let mut wire = Wire::open(&self.profile)?;
        if wire.instance != instance {
            return Ok(Start {
                code: "stale-instance".into(),
                run_id: 0,
                instance: wire.instance,
                status: 409,
            });
        }
        if !catalog::key(request) || !catalog::key(song) {
            return Err(invalid());
        }
        let reply = wire.request(&format!("start {request} {song}"))?;
        let [code, run] = reply.as_slice() else {
            return Err(invalid());
        };
        let status = match code.as_str() {
            "accepted" => 200,
            "invalid-id" => 404,
            "busy" | "conflict" | "not-ready" | "limit" | "selection-failed" => 409,
            "invalid" => 400,
            _ => return Err(invalid()),
        };
        Ok(Start {
            code: code.clone(),
            run_id: number(run)?,
            instance: wire.instance,
            status,
        })
    }

    pub fn control_run(&self, run_id: u64, instance: &str, action: RunAction) -> io::Result<Start> {
        let mut wire = Wire::open(&self.profile)?;
        if wire.instance != instance {
            return Ok(Start {
                code: "stale-instance".into(),
                run_id: 0,
                instance: wire.instance,
                status: 409,
            });
        }
        let verb = match action {
            RunAction::Skip => "skip",
            RunAction::Cancel => "cancel",
            RunAction::Pause => "pause",
            RunAction::Resume => "resume",
        };
        let reply = wire.request(&format!("{verb} {run_id}"))?;
        let [code, run] = reply.as_slice() else {
            return Err(invalid());
        };
        let (code, status) = match code.as_str() {
            "stopped" if number::<u64>(run)? == run_id => ("stopped", 200),
            "paused" | "playing" | "resuming" if number::<u64>(run)? == run_id => {
                (code.as_str(), 200)
            }
            "stale-run" | "stop-blocked" | "busy" => (code.as_str(), 409),
            "invalid" => ("stop-unavailable", 409),
            _ => return Err(invalid()),
        };
        Ok(Start {
            code: code.into(),
            run_id: number(run)?,
            instance: wire.instance,
            status,
        })
    }

    pub fn navigate(&self, action: Navigation, instance: &str) -> io::Result<Start> {
        let mut wire = Wire::open(&self.profile)?;
        let status = if wire.instance != instance {
            ("stale-instance", 409)
        } else {
            let verb = match action {
                Navigation::Setup => "setup",
                Navigation::Confirm => "confirm",
                Navigation::Lobby => "lobby",
            };
            let reply = wire.request(verb)?;
            match reply.as_slice() {
                [code, run] if code == "navigated" && run == "0" => ("navigated", 200),
                [code, _] if code == "not-ready" => ("not-ready", 409),
                [code, _] if code == "busy" => ("busy", 409),
                [code, _] if code == "invalid" => ("navigation-unavailable", 409),
                _ => return Err(invalid()),
            }
        };
        Ok(Start {
            code: status.0.into(),
            run_id: 0,
            instance: wire.instance,
            status: status.1,
        })
    }

    pub fn request_reload(&self, instance: &str) -> io::Result<bool> {
        let mut wire = Wire::open(&self.profile)?;
        Ok(wire.instance == instance && wire.request("reload")? == ["reload-queued", "0"])
    }
}

struct Wire {
    stream: BufReader<TcpStream>,
    instance: String,
}

impl Wire {
    fn open(profile: &Path) -> io::Result<Self> {
        let mut session = Vec::new();
        File::open(profile.join("session"))?
            .take(512)
            .read_to_end(&mut session)?;
        let (port, token): (u16, String) =
            serde_json::from_slice(&session).map_err(|_| invalid())?;
        if port == 0 || !is_hex(&token, 64) {
            return Err(invalid());
        }
        let socket =
            TcpStream::connect_timeout(&SocketAddr::from((Ipv4Addr::LOCALHOST, port)), TIMEOUT)?;
        socket.set_read_timeout(Some(TIMEOUT))?;
        socket.set_write_timeout(Some(TIMEOUT))?;
        let digest = Sha256::digest(format!("karaflow-usdx-instance:{token}"));
        let mut wire = Self {
            stream: BufReader::new(socket),
            instance: hex::encode(&digest[..16]),
        };
        if wire.request(&format!("auth {token}"))? != ["ok", "1"] {
            return Err(invalid());
        }
        Ok(wire)
    }

    fn request(&mut self, line: &str) -> io::Result<Vec<String>> {
        writeln!(self.stream.get_mut(), "{line}")?;
        for _ in 0..32 {
            let mut line = Vec::new();
            (&mut self.stream).take(512).read_until(b'\n', &mut line)?;
            if line.last() != Some(&b'\n') || !line.is_ascii() {
                return Err(invalid());
            }
            let words: Vec<_> = std::str::from_utf8(&line)
                .map_err(|_| invalid())?
                .split_ascii_whitespace()
                .map(str::to_owned)
                .collect();
            match words.first().map(String::as_str) {
                Some("ended") => continue,
                Some(_) => return Ok(words),
                None => return Err(invalid()),
            }
        }
        Err(invalid())
    }

    fn catalog(&mut self, revision: &str) -> io::Result<Vec<Song>> {
        let reply = self.request(&format!("catalog {revision}"))?;
        let [kind, returned, size] = reply.as_slice() else {
            return Err(invalid());
        };
        let size: usize = number(size)?;
        if kind != "catalog" || returned != revision || !(2..=8 * 1024 * 1024).contains(&size) {
            return Err(invalid());
        }
        let mut data = vec![0; size];
        self.stream.read_exact(&mut data)?;
        let rows = serde_json::from_slice(&data).map_err(|_| invalid())?;
        catalog::project(rows).ok_or_else(invalid)
    }
}

pub fn is_hex(value: &str, length: usize) -> bool {
    value.len() == length
        && value
            .bytes()
            .all(|byte| matches!(byte, b'0'..=b'9' | b'a'..=b'f'))
}

fn number<T: std::str::FromStr>(value: &str) -> io::Result<T> {
    value.parse().map_err(|_| invalid())
}

fn invalid() -> io::Error {
    io::Error::new(io::ErrorKind::InvalidData, "respuesta de USDX inválida")
}
