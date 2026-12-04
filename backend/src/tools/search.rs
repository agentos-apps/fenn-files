use super::{directory, preview};
use crate::Result;
use serde_json::{json, Value};
use std::{
    fs,
    io::{Read, Seek, SeekFrom},
    path::{Path, PathBuf},
};

pub fn resolve(cwd: &Path, path: &str) -> PathBuf {
    if path == "~" {
        return dirs::home_dir().unwrap_or_else(|| cwd.into());
    }
    if let Some(tail) = path.strip_prefix("~/") {
        return dirs::home_dir().unwrap_or_else(|| cwd.into()).join(tail);
    }
    cwd.join(path)
}
pub fn iso_time(millis: i64) -> String {
    chrono::DateTime::from_timestamp_millis(millis)
        .unwrap_or_default()
        .to_rfc3339_opts(chrono::SecondsFormat::Millis, true)
}
pub fn read_file(path: &Path, q: &Value) -> Result<Value> {
    let mut file = fs::File::open(path)?;
    if !file.metadata()?.is_file() {
        return Err("Select a regular file".into());
    }
    let offset = q["offset"].as_u64().unwrap_or(0);
    let max = q["max_bytes"]
        .as_u64()
        .unwrap_or(65536)
        .clamp(1, 1024 * 1024);
    let len = file.metadata()?.len();
    let offset = offset.min(len);
    file.seek(SeekFrom::Start(offset))?;
    let mut bytes = Vec::new();
    file.take(max).read_to_end(&mut bytes)?;
    let truncated = offset + (bytes.len() as u64) < len;
    let content =
        if offset == 0 && (bytes.starts_with(&[255, 254]) || bytes.starts_with(&[254, 255])) {
            let little = bytes[0] == 255;
            let words: Vec<_> = bytes[2..]
                .as_chunks::<2>()
                .0
                .iter()
                .map(|&word| {
                    if little {
                        u16::from_le_bytes(word)
                    } else {
                        u16::from_be_bytes(word)
                    }
                })
                .collect();
            String::from_utf16_lossy(&words)
        } else {
            let delimited_preview = offset == 0
                && q["preview"].as_bool() == Some(true)
                && path.extension().is_some_and(|ext| {
                    ext.eq_ignore_ascii_case("csv") || ext.eq_ignore_ascii_case("tsv")
                });
            let text = if delimited_preview {
                preview::decode_delimited(&bytes, truncated)
            } else {
                String::from_utf8_lossy(&bytes)
            };
            text.trim_start_matches('\u{feff}').to_owned()
        };
    Ok(
        json!({"path":path,"content":content,"offset":offset,"bytes":len,"read_bytes":bytes.len(),"truncated":truncated}),
    )
}
pub fn listing(op: &str, cwd: &Path, q: &Value) -> Result<Value> {
    let requested = q["path"].as_str().unwrap_or("");
    let root = resolve(cwd, requested);
    if !root.is_dir() {
        return Err("Directory does not exist".into());
    }
    let max = q["max_entries"]
        .as_u64()
        .unwrap_or(if op == "tree" { 500 } else { 200 })
        .clamp(1, 500) as usize;
    let take = q["top_k"]
        .as_u64()
        .map(|v| (v as usize).clamp(1, max))
        .unwrap_or(max);
    let recursive = op != "ls" || q["recursive"].as_bool() == Some(true);
    let depth = if recursive {
        q["max_depth"]
            .as_u64()
            .unwrap_or(match op {
                "tree" => 2,
                "glob" => 8,
                _ => 4,
            })
            .clamp(1, 64) as usize
    } else {
        1
    };
    let hidden = q["show_hidden"].as_bool().unwrap_or(false);
    let query = q["name_contains"].as_str().unwrap_or("").to_lowercase();
    let ext = q["ext"]
        .as_str()
        .unwrap_or("")
        .trim_start_matches('.')
        .to_lowercase();
    let glob = if op == "glob" {
        Some(
            globset::GlobBuilder::new(q["pattern"].as_str().ok_or("Missing pattern")?)
                .literal_separator(true)
                .build()?
                .compile_matcher(),
        )
    } else {
        None
    };
    let abs_query = Path::new(requested).is_absolute();
    let absolute = abs_query || q["absolute_path"].as_bool() == Some(true);
    let sort = q["sort_by"].as_str().unwrap_or("name");
    let descending = q["sort_order"].as_str().unwrap_or("asc") == "desc";
    let mut found = Vec::new();
    let mut stack = vec![(root.clone(), 1usize)];
    while let Some((parent, level)) = stack.pop() {
        let mut rows = match directory::list(&parent) {
            Ok(v) => v,
            Err(e) if level == 1 => return Err(e.into()),
            Err(_) => continue,
        };
        rows.sort_by_cached_key(|r| (!r.is_dir(), r.0.to_lowercase()));
        let mut dirs = Vec::new();
        for row in rows {
            if row.0 == ".fenn" || !hidden && (row.0.starts_with('.') || row.0.starts_with("~$")) {
                continue;
            }
            let path = parent.join(&row.0);
            let relative = path.strip_prefix(&root)?.to_path_buf();
            if row.1 == 1 && level < depth {
                dirs.push((path.clone(), level + 1));
            }
            if q["is_directory"]
                .as_bool()
                .is_some_and(|v| v != row.is_dir())
                || !row.0.to_lowercase().contains(&query)
                || !ext.is_empty()
                    && !path
                        .extension()
                        .is_some_and(|v| v.to_string_lossy().eq_ignore_ascii_case(&ext))
                || glob
                    .as_ref()
                    .is_some_and(|g| !g.is_match(&relative) && !g.is_match(&row.0))
            {
                continue;
            }
            found.push((row, relative, path, level));
            if sort == "name" && op != "ls" && found.len() > take {
                break;
            }
        }
        if sort == "name" && op != "ls" && found.len() > take {
            break;
        }
        stack.extend(dirs.into_iter().rev());
    }
    if op == "ls" {
        found.sort_by(|(a, ap, _, _), (b, bp, _, _)| {
            let name = || {
                ap.to_string_lossy()
                    .to_lowercase()
                    .cmp(&bp.to_string_lossy().to_lowercase())
            };
            if sort != "name" && a.is_dir() != b.is_dir() {
                return a.is_dir().cmp(&b.is_dir());
            }
            let primary = match sort {
                "size" => a.2.cmp(&b.2),
                "time" => a.4.cmp(&b.4),
                _ => name(),
            };
            (if descending {
                primary.reverse()
            } else {
                primary
            })
            .then_with(name)
        });
    }
    let truncated = found.len() > take;
    found.truncate(take);
    let items: Vec<_> = found
        .into_iter()
        .map(|(e, rel, path, depth)| {
            if op == "tree" {
                let display = if absolute { &path } else { &rel };
                let suffix = if e.is_dir() { "/" } else { "" };
                return json!(format!(
                    "{}{suffix}",
                    display.to_string_lossy().replace('\\', "/")
                ));
            }
            let mut v = json!({"name":e.0});
            if e.is_dir() {
                v["is_dir"] = json!(true)
            }
            if depth > 1 {
                v["depth"] = json!(depth - 1)
            }
            if !abs_query {
                v["relative_path"] = json!(rel)
            }
            if absolute {
                v["path"] = json!(path)
            }
            if q["all"].as_bool() == Some(true) || sort == "size" {
                v["bytes"] = json!(e.2)
            }
            if q["all"].as_bool() == Some(true) || sort == "time" {
                v["mtime"] = json!(iso_time(e.4))
            }
            v
        })
        .collect();
    let mut result = json!({"path":root,"entries":items,"count":items.len(),"truncated":truncated});
    if op == "ls" {
        for key in ["sort_by", "sort_order", "top_k"] {
            if let Some(value) = q.get(key) {
                result[key] = value.clone()
            }
        }
    }
    if op == "glob" {
        result["pattern"] = q["pattern"].clone()
    }
    Ok(result)
}
