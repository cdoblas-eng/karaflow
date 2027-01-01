// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, HashMap, HashSet};
use unicode_casefold::UnicodeCaseFold;
use unicode_normalization::{UnicodeNormalization, char::is_combining_mark};

pub const MAX_SONGS: usize = 8192;
pub const DEFAULT_PAGE_SIZE: usize = 20;
pub const MIN_PAGE_SIZE: usize = 1;
pub const MAX_PAGE_SIZE: usize = 100;
const MISSING: &str = "__missing__";

#[derive(Clone, Debug, Serialize)]
pub struct Song {
    pub id: String,
    pub title: String,
    pub artist: String,
    pub variant: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub language: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub genres: Option<Vec<String>>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub decade: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub format: Option<String>,
}

#[derive(Default, Deserialize)]
#[serde(default)]
pub struct RawSong {
    id: String,
    title: String,
    artist: String,
    edition: String,
    language: String,
    genre: String,
    duet: bool,
    year: Option<i64>,
    creator: String,
}

#[derive(Default)]
pub struct Search {
    pub query: String,
    pub offset: usize,
    pub page_size: Option<usize>,
    pub language: String,
    pub genre: String,
    pub decade: String,
    pub format: String,
}

#[derive(Serialize)]
pub struct Choice {
    value: String,
    label: String,
    count: usize,
}

pub fn folded(value: &str) -> String {
    value
        .case_fold()
        .nfkd()
        .filter(|ch| !is_combining_mark(*ch))
        .collect()
}

pub fn key(value: &str) -> bool {
    (1..=48).contains(&value.len())
        && value
            .bytes()
            .all(|c| c.is_ascii_alphanumeric() || c == b'-' || c == b'_')
}

fn text(value: &str) -> String {
    value
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
        .chars()
        .take(300)
        .collect()
}

fn tag(value: &str) -> String {
    let value: String = text(value).chars().take(120).collect();
    if matches!(
        folded(&value).as_str(),
        "-" | "unknown" | "desconocido" | "n/a"
    ) {
        String::new()
    } else {
        value
    }
}

fn language(value: &str) -> String {
    let value = tag(value);
    match folded(&value).as_str() {
        "english" => "Inglés",
        "spanish" | "espanol" => "Español",
        "french" => "Francés",
        "german" => "Alemán",
        "portuguese" => "Portugués",
        "italian" => "Italiano",
        "japanese" => "Japonés",
        "korean" => "Coreano",
        "catalan" => "Catalán",
        "galician" => "Gallego",
        "basque" => "Euskera",
        _ => &value,
    }
    .to_owned()
}

fn genres(value: &str) -> Vec<String> {
    let mut keys = HashSet::new();
    text(value)
        .split(['/', ';', ','])
        .filter_map(|part| {
            let part = tag(part);
            let canonical = match folded(&part).as_str() {
                "" => return None,
                "reggaeton" | "regueton" => "Reguetón",
                "pop rock" => "Pop rock",
                "banda sonora" | "bandas sonoras" | "soundtrack" => "Banda sonora",
                "villancico" | "villancicos" | "holiday" | "christmas" => "Villancicos",
                "electronica" | "electronic" => "Electrónica",
                "alternativa" | "alternative" => "Alternativa",
                "indie rock" => "Indie",
                "latino" | "latin" | "musica latina" => "Latina",
                "pop en espanol" => "Pop",
                "rock en espanol" => "Rock",
                "urbano latino" => "Urbano",
                "hip hop" | "rap" => "Hip hop",
                _ => &part,
            };
            keys.insert(folded(canonical)).then(|| canonical.to_owned())
        })
        .collect()
}

pub fn project(raw: Vec<RawSong>) -> Option<Vec<Song>> {
    if raw.len() > MAX_SONGS {
        return None;
    }
    let mut ids = HashSet::new();
    let mut counts = HashMap::new();
    let mut rows = Vec::with_capacity(raw.len());
    for row in raw {
        if !key(&row.id) || !ids.insert(row.id.clone()) {
            return None;
        }
        let title = text(&row.title);
        let artist = text(&row.artist);
        let group = (folded(&artist), folded(&title));
        *counts.entry(group.clone()).or_insert(0) += 1;
        let format = if row.duet { "Dúo" } else { "Solo" };
        let language = language(&row.language);
        let year = row.year.filter(|year| (1..=9999).contains(year));
        let decade = match year {
            None => String::new(),
            Some(0..=1959) => "Anteriores".into(),
            Some(year) => format!("{}s", year / 10 * 10),
        };
        let details = vec![
            text(&row.edition),
            format.into(),
            language.clone(),
            year.map(|year| year.to_string()).unwrap_or_default(),
            text(&row.creator),
        ];
        let order: Vec<_> = details.iter().map(|detail| folded(detail)).collect();
        let song = Song {
            id: row.id,
            title,
            artist,
            variant: String::new(),
            language: Some(language),
            genres: Some(genres(&row.genre)),
            decade: Some(decade),
            format: Some(format.into()),
        };
        rows.push((group, order, details, song));
    }
    rows.sort_by(|a, b| (&a.0, &a.1).cmp(&(&b.0, &b.1)));
    let mut numbers = HashMap::new();
    Some(
        rows.into_iter()
            .map(|(group, _, mut details, mut song)| {
                let total = counts[&group];
                if total > 1 {
                    let number = numbers.entry(group).or_insert(0);
                    *number += 1;
                    details.insert(0, format!("Versión {number} de {total}"));
                }
                song.variant = details
                    .into_iter()
                    .filter(|detail| !detail.is_empty())
                    .collect::<Vec<_>>()
                    .join(" · ");
                song
            })
            .collect(),
    )
}

fn values<'a>(song: &'a Song, field: &str) -> Vec<&'a str> {
    if field == "genre" {
        return song
            .genres
            .as_deref()
            .unwrap_or_default()
            .iter()
            .map(String::as_str)
            .collect();
    }
    let value = match field {
        "language" => &song.language,
        "decade" => &song.decade,
        _ => &song.format,
    };
    value
        .as_deref()
        .filter(|value| !value.is_empty())
        .into_iter()
        .collect()
}

fn matches(song: &Song, field: &str, selected: &str) -> bool {
    if selected.is_empty() {
        return true;
    }
    let values = values(song, field);
    if selected == MISSING {
        return values.is_empty();
    }
    values.into_iter().any(|value| folded(value) == selected)
}

pub fn search(catalog: &[Song], search: &Search, size: usize) -> serde_json::Value {
    let query = folded(&search.query);
    let mut facets = BTreeMap::new();
    for (field, missing) in [
        ("language", "Sin idioma indicado"),
        ("genre", "Sin género indicado"),
        ("decade", "Sin año indicado"),
        ("format", "Sin formato indicado"),
    ] {
        let mut choices = BTreeMap::new();
        let mut empty = 0;
        for song in catalog {
            let entries = values(song, field);
            empty += usize::from(entries.is_empty());
            for label in entries {
                let key = folded(label);
                choices
                    .entry(key.clone())
                    .or_insert_with(|| Choice {
                        value: key,
                        label: label.to_owned(),
                        count: 0,
                    })
                    .count += 1;
            }
        }
        let mut ordered: Vec<_> = if field == "decade" {
            let earlier = choices.remove("anteriores");
            choices.into_values().rev().chain(earlier).collect()
        } else {
            choices.into_values().collect()
        };
        if empty > 0 {
            ordered.push(Choice {
                value: MISSING.into(),
                label: missing.into(),
                count: empty,
            });
        }
        facets.insert(field, ordered);
    }
    let matches: Vec<_> = catalog
        .iter()
        .filter(|song| {
            if !matches(song, "language", &search.language)
                || !matches(song, "genre", &search.genre)
                || !matches(song, "decade", &search.decade)
                || !matches(song, "format", &search.format)
            {
                return false;
            }
            let title = folded(&format!("{} {}", song.title, song.artist));
            query.split_whitespace().all(|word| title.contains(word))
        })
        .collect();
    let start = search.offset.min(matches.len());
    let end = (start + size).min(matches.len());
    serde_json::json!({"songs": matches[start..end], "total": matches.len(), "offset": search.offset,
                      "pageSize": size, "facets": facets})
}
