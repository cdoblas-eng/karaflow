// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

use crate::room::{Reply, code};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::{path::PathBuf, process::Command, sync::Mutex};

#[derive(Deserialize, Serialize)]
#[serde(tag = "action", rename_all = "lowercase", deny_unknown_fields)]
pub enum Request {
    Sources,
    Search { source: String, q: String },
    Install { source: String, song: String },
    Lookup { source: String, song: String },
    Import,
    Reload,
}

impl Request {
    pub fn writes_library(&self) -> bool {
        matches!(self, Self::Install { .. } | Self::Import)
    }

    fn valid(&self) -> bool {
        let key = |value: &str| crate::engine::is_hex(value, 32);
        match self {
            Self::Search { source, q } => key(source) && q.chars().count() <= 96,
            Self::Install { source, song } | Self::Lookup { source, song } => {
                key(source) && key(song)
            }
            _ => true,
        }
    }
}

pub struct Sources {
    pub python: PathBuf,
    pub script: PathBuf,
    pub profile: PathBuf,
    pub library: PathBuf,
    pub repositories: Vec<String>,
    pub operation: Mutex<()>,
}

impl Sources {
    pub fn run(&self, request: &Request) -> Reply {
        if !request.valid() {
            return code(400, "invalid-source-request");
        }
        let Ok(_operation) = self.operation.try_lock() else {
            return code(409, "source-busy");
        };
        let result = Command::new(&self.python)
            .arg("-B")
            .arg(&self.script)
            .arg(&self.profile)
            .arg(&self.library)
            .arg(serde_json::to_string(&self.repositories).unwrap())
            .arg(serde_json::to_string(request).unwrap())
            .output();
        let data = result
            .ok()
            .filter(|output| output.status.success())
            .and_then(|output| serde_json::from_slice::<Value>(&output.stdout).ok());
        match data {
            Some(data) if data.is_object() => match data["code"].as_str() {
                Some("already-installed" | "import-cancelled") => (409, data),
                Some("invalid-source" | "song-unavailable") => (404, data),
                Some("invalid-package" | "package-too-large") => (422, data),
                Some(_) => (503, data),
                None => (200, data),
            },
            _ => code(503, "source-unavailable"),
        }
    }
}
