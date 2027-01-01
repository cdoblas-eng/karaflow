// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

use crate::{
    catalog::folded,
    room::{Reply, code},
};
use chrono::{SecondsFormat, Utc};
use rusqlite::{Connection, OptionalExtension, TransactionBehavior, params};
use serde::{Deserialize, Serialize};
use serde_json::json;
use sha2::{Digest, Sha256};
use std::{
    fs, io,
    os::unix::fs::DirBuilderExt,
    path::{Path, PathBuf},
    time::Duration,
};

const MAX_SUGGESTIONS_PER_GUEST: i64 = 20;

pub struct Store(PathBuf);

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Suggestion {
    title: String,
    artist: String,
}

pub struct Package {
    pub source: String,
    pub song: String,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Review {
    id: i64,
    state: String,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct Item {
    id: i64,
    title: String,
    artist: String,
    state: String,
    last_suggested: String,
    votes: i64,
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    downloadable: bool,
}

impl Store {
    pub fn open(path: PathBuf) -> Result<Self, Box<dyn std::error::Error>> {
        if let Some(parent) = path
            .parent()
            .filter(|parent| !parent.as_os_str().is_empty())
        {
            fs::DirBuilder::new()
                .recursive(true)
                .mode(0o700)
                .create(parent)?;
        }
        let store = Self(path);
        store.connect()?.execute_batch(
            "CREATE TABLE IF NOT EXISTS suggestions (
                id INTEGER PRIMARY KEY, title TEXT NOT NULL, artist TEXT NOT NULL,
                title_key TEXT NOT NULL, artist_key TEXT NOT NULL,
                state TEXT NOT NULL DEFAULT 'pending', last_suggested TEXT NOT NULL,
                UNIQUE (title_key, artist_key)
            );
            CREATE TABLE IF NOT EXISTS votes (
                suggestion_id INTEGER NOT NULL REFERENCES suggestions(id),
                guest_key TEXT NOT NULL, PRIMARY KEY (suggestion_id, guest_key)
            );
            CREATE INDEX IF NOT EXISTS votes_by_guest ON votes(guest_key);
            CREATE TABLE IF NOT EXISTS suggestion_packages (
                suggestion_id INTEGER PRIMARY KEY REFERENCES suggestions(id),
                source TEXT NOT NULL, song TEXT NOT NULL
            );",
        )?;
        Ok(store)
    }

    pub fn default_path() -> io::Result<PathBuf> {
        let home = std::env::var_os("HOME").ok_or_else(|| io::Error::other("HOME no definido"))?;
        Ok(Path::new(&home).join("Library/Application Support/Karaflow/suggestions.sqlite3"))
    }

    fn connect(&self) -> rusqlite::Result<Connection> {
        let db = Connection::open(&self.0)?;
        db.busy_timeout(Duration::from_secs(1))?;
        db.pragma_update(None, "foreign_keys", true)?;
        Ok(db)
    }

    pub fn add(&self, suggestion: Suggestion, guest: &str) -> rusqlite::Result<Reply> {
        self.add_with_package(suggestion, guest, None)
    }

    pub fn request_package(
        &self,
        title: String,
        artist: String,
        package: Package,
        guest: &str,
    ) -> rusqlite::Result<Reply> {
        self.add_with_package(Suggestion { title, artist }, guest, Some(package))
    }

    fn add_with_package(
        &self,
        suggestion: Suggestion,
        guest: &str,
        package: Option<Package>,
    ) -> rusqlite::Result<Reply> {
        let normalize = |text: String| text.split_whitespace().collect::<Vec<_>>().join(" ");
        let title = normalize(suggestion.title);
        let artist = normalize(suggestion.artist);
        let mut title_key = folded(&title);
        let artist_key = folded(&artist);
        if [(&title, &title_key), (&artist, &artist_key)]
            .iter()
            .any(|(text, key)| {
                key.is_empty() || text.chars().count() > 80 || text.chars().any(char::is_control)
            })
        {
            return Ok(code(400, "invalid-body"));
        }
        if let Some(package) = &package {
            title_key.push_str(&format!("\u{1f}{}:{}", package.source, package.song));
        }
        let guest = hex::encode(Sha256::digest(guest));
        let now = Utc::now().to_rfc3339_opts(SecondsFormat::Secs, false);
        let mut db = self.connect()?;
        let tx = db.transaction_with_behavior(TransactionBehavior::Immediate)?;
        let existing: Option<i64> = tx
            .query_row(
                "SELECT id FROM suggestions WHERE title_key = ? AND artist_key = ?",
                params![title_key, artist_key],
                |row| row.get(0),
            )
            .optional()?;
        if let Some(id) = existing
            && tx
                .query_row(
                    "SELECT 1 FROM votes WHERE suggestion_id = ? AND guest_key = ?",
                    params![id, guest],
                    |_| Ok(()),
                )
                .optional()?
                .is_some()
        {
            return Ok(code(200, "already-suggested"));
        }
        let count: i64 = tx.query_row(
            "SELECT COUNT(*) FROM votes WHERE guest_key = ?",
            [&guest],
            |row| row.get(0),
        )?;
        if count >= MAX_SUGGESTIONS_PER_GUEST {
            return Ok((
                429,
                json!({"code": "suggestion-limit", "limit": MAX_SUGGESTIONS_PER_GUEST}),
            ));
        }
        let id = if let Some(id) = existing {
            tx.execute(
                "UPDATE suggestions SET last_suggested = ? WHERE id = ?",
                params![now, id],
            )?;
            id
        } else {
            tx.execute(
                "INSERT INTO suggestions(title, artist, title_key, artist_key, last_suggested) VALUES (?, ?, ?, ?, ?)",
                params![title, artist, title_key, artist_key, now])?;
            tx.last_insert_rowid()
        };
        tx.execute(
            "INSERT INTO votes(suggestion_id, guest_key) VALUES (?, ?)",
            params![id, guest],
        )?;
        if let Some(package) = package {
            tx.execute(
                "INSERT OR IGNORE INTO suggestion_packages VALUES (?, ?, ?)",
                params![id, package.source, package.song],
            )?;
        }
        tx.commit()?;
        Ok(code(201, "suggested"))
    }

    pub fn list(&self) -> rusqlite::Result<Reply> {
        let db = self.connect()?;
        let mut query = db.prepare(
            "SELECT s.id, s.title, s.artist, s.state, s.last_suggested, COUNT(*),
                    EXISTS(SELECT 1 FROM suggestion_packages p WHERE p.suggestion_id = s.id)
             FROM suggestions s JOIN votes v ON v.suggestion_id = s.id
             GROUP BY s.id
             ORDER BY CASE s.state WHEN 'pending' THEN 0 WHEN 'shortlisted' THEN 1 ELSE 2 END,
                      COUNT(*) DESC, s.last_suggested DESC, s.id DESC",
        )?;
        let items = query
            .query_map([], |row| {
                Ok(Item {
                    id: row.get(0)?,
                    title: row.get(1)?,
                    artist: row.get(2)?,
                    state: row.get(3)?,
                    last_suggested: row.get(4)?,
                    votes: row.get(5)?,
                    downloadable: row.get(6)?,
                })
            })?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        Ok((200, json!({"suggestions": items})))
    }

    pub fn package(&self, id: i64) -> rusqlite::Result<Option<Package>> {
        self.connect()?
            .query_row(
                "SELECT p.source, p.song FROM suggestion_packages p JOIN suggestions s
             ON s.id = p.suggestion_id WHERE s.id = ? AND s.state IN ('pending', 'shortlisted')",
                [id],
                |row| {
                    Ok(Package {
                        source: row.get(0)?,
                        song: row.get(1)?,
                    })
                },
            )
            .optional()
    }

    pub fn installed(&self, id: i64) -> rusqlite::Result<()> {
        self.connect()?.execute(
            "UPDATE suggestions SET state = 'installed' WHERE id = ?",
            [id],
        )?;
        Ok(())
    }

    pub fn review(&self, review: Review) -> rusqlite::Result<Reply> {
        if !(1..(1 << 53)).contains(&review.id)
            || !matches!(
                review.state.as_str(),
                "pending" | "shortlisted" | "dismissed"
            )
        {
            return Ok(code(400, "invalid-body"));
        }
        let rows = self.connect()?.execute(
            "UPDATE suggestions SET state = ? WHERE id = ? AND state <> 'installed'",
            params![review.state, review.id],
        )?;
        Ok(if rows == 0 {
            code(404, "not-found")
        } else {
            code(200, "reviewed")
        })
    }
}
