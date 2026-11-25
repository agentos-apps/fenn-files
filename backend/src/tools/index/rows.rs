use super::super::{
    directory::{millis, Entry},
    storage::Database,
};
use crate::Result;
use rusqlite::{params, CachedStatement, Transaction, TransactionBehavior};
use serde_json::{json, Value};
use std::{
    collections::HashMap,
    path::{Path, MAIN_SEPARATOR},
    time::SystemTime,
};

pub(super) fn ignored(db: &Database, folder: &Path, name: &str) -> bool {
    name == ".fenn"
        || name.starts_with(".fenn-copy-")
        || (name.starts_with("app.db") && db.is_database_file(&folder.join(name)))
}

struct Writer<'a> {
    folder: &'a str,
    now: i64,
    insert: CachedStatement<'a>,
    remove: CachedStatement<'a>,
    forget: CachedStatement<'a>,
}

impl<'a> Writer<'a> {
    fn new(tx: &'a Transaction<'_>, folder: &'a str) -> Result<Self> {
        let insert = tx.prepare_cached(
            "INSERT INTO files(folder,name,ext,is_directory,size,mtime_ms,indexed_at_ms)
             VALUES(?,?,?,?,?,?,?)
             ON CONFLICT(folder,name) DO UPDATE SET is_directory=excluded.is_directory,
                 size=excluded.size, mtime_ms=excluded.mtime_ms, indexed_at_ms=excluded.indexed_at_ms
             WHERE files.is_directory != excluded.is_directory OR files.size != excluded.size OR files.mtime_ms != excluded.mtime_ms",
        )?;
        let remove = tx.prepare_cached("DELETE FROM files WHERE folder=? AND name=?")?;
        let forget = tx.prepare_cached(
            "DELETE FROM indexed_folders WHERE folder=?1 OR (folder>=?2 AND folder<?3)",
        )?;
        Ok(Self {
            folder,
            now: millis(SystemTime::now()),
            insert,
            remove,
            forget,
        })
    }

    fn put(&mut self, row: &Entry) -> Result<()> {
        let ext = Path::new(&row.0)
            .extension()
            .and_then(|e| e.to_str())
            .unwrap_or("")
            .to_lowercase();
        self.insert.execute(params![
            self.folder,
            row.0,
            ext,
            row.is_dir(),
            row.2,
            row.4,
            self.now
        ])?;
        Ok(())
    }

    fn delete(&mut self, name: &str) -> Result<()> {
        self.remove.execute(params![self.folder, name])?;
        Ok(())
    }

    fn forget_subtree(&mut self, name: &str) -> Result<()> {
        let path = Path::new(self.folder).join(name);
        let key = path.to_string_lossy();
        // All descendants start with the separator. A binary range uses the primary key even for names containing SQL wildcards.
        let after_separator = char::from(MAIN_SEPARATOR as u8 + 1);
        self.forget.execute(params![
            key,
            format!("{key}{MAIN_SEPARATOR}"),
            format!("{key}{after_separator}")
        ])?;
        Ok(())
    }
}

/// Reconcile one folder in a transaction. An unchanged file keeps its original indexing timestamp.
pub(super) fn sync(
    db: &Database,
    folder: &Path,
    full: Option<&[Entry]>,
    changes: HashMap<String, Option<Entry>>,
) -> Result<()> {
    let key = folder.to_string_lossy();
    db.with(|conn| {
        let tx = conn.transaction_with_behavior(TransactionBehavior::Immediate)?;
        {
            let mut write = Writer::new(&tx, &key)?;
            let indexed = if let Some(rows) = full {
                tx.execute(
                    "INSERT OR IGNORE INTO indexed_folders(folder) VALUES(?)",
                    [key.as_ref()],
                )?;
                let mut old = tx
                    .prepare_cached(
                        "SELECT name,is_directory,size,mtime_ms FROM files WHERE folder=?",
                    )?
                    .query_map([key.as_ref()], |r| {
                        Ok((
                            r.get::<_, String>(0)?,
                            (
                                r.get::<_, bool>(1)?,
                                r.get::<_, u64>(2)?,
                                r.get::<_, i64>(3)?,
                            ),
                        ))
                    })?
                    .collect::<rusqlite::Result<HashMap<_, _>>>()?;
                for row in rows {
                    if ignored(db, folder, &row.0) {
                        continue;
                    }
                    let previous = old.remove(&row.0);
                    if changes.contains_key(&row.0)
                        || previous == Some((row.is_dir(), row.2, row.4))
                    {
                        continue;
                    }
                    if !row.is_dir() && previous.is_some_and(|(dir, _, _)| dir) {
                        write.forget_subtree(&row.0)?;
                    }
                    write.put(row)?;
                }
                for (name, (dir, _, _)) in old {
                    if changes.contains_key(&name) {
                        continue;
                    }
                    write.delete(&name)?;
                    if dir {
                        write.forget_subtree(&name)?;
                    }
                }
                true
            } else {
                tx.query_row(
                    "SELECT EXISTS(SELECT 1 FROM indexed_folders WHERE folder=?)",
                    [key.as_ref()],
                    |r| r.get::<_, bool>(0),
                )?
            };
            for (name, row) in changes {
                if !row.as_ref().is_some_and(Entry::is_dir) {
                    write.forget_subtree(&name)?;
                }
                if indexed {
                    match row {
                        Some(entry) => write.put(&entry)?,
                        None => write.delete(&name)?,
                    }
                }
            }
        }
        tx.commit()?;
        Ok(())
    })
}

pub(super) fn query(db: &Database, folder: &Path, q: &Value) -> Result<Value> {
    let limit = q["limit"].as_i64().unwrap_or(200).clamp(1, 500);
    let offset = q["offset"].as_i64().unwrap_or(0).max(0);
    let recent = q["modified_within_days"]
        .as_i64()
        .filter(|days| *days >= 0)
        .map(|days| millis(SystemTime::now()).saturating_sub(days.saturating_mul(86_400_000)));
    let earliest = recent.max(q["min_mtime_ms"].as_i64());
    let order = if q["order_by_mtime_desc"].as_bool().unwrap_or(true) {
        "mtime_ms DESC,name"
    } else {
        "name COLLATE NOCASE,name"
    };
    db.with(|conn| {
        let mut stmt = conn.prepare_cached(&format!(
            "SELECT name,ext,is_directory,size,mtime_ms,indexed_at_ms FROM files
             WHERE folder=?1 AND (?2='' OR instr(lower(name),lower(?2))>0) AND (?3='' OR ext=?3)
               AND (?4 IS NULL OR is_directory=?4) AND (?5 IS NULL OR size>=?5) AND (?6 IS NULL OR size<=?6)
               AND (?7 IS NULL OR mtime_ms>=?7) AND (?8 IS NULL OR mtime_ms<=?8)
             ORDER BY {order} LIMIT ?9 OFFSET ?10"
        ))?;
        let filter = params![
            folder.to_string_lossy(), q["name_contains"].as_str().unwrap_or(""),
            q["ext"].as_str().unwrap_or("").trim_start_matches('.').to_lowercase(),
            q["is_directory"].as_bool(), q["min_size"].as_i64(), q["max_size"].as_i64(),
            earliest, q["max_mtime_ms"].as_i64(), limit, offset,
        ];
        let rows = stmt.query_map(filter, |r| {
            let name = r.get::<_, String>(0)?;
            Ok(json!({
                "path": folder.join(&name), "name": name, "ext": r.get::<_, String>(1)?,
                "is_directory": r.get::<_, bool>(2)?, "size": r.get::<_, i64>(3)?,
                "mtime_ms": r.get::<_, i64>(4)?, "indexed_at_ms": r.get::<_, i64>(5)?,
            }))
        })?.collect::<rusqlite::Result<Vec<_>>>()?;
        Ok(json!({"success":true,"data":{"folder_path":folder,"count":rows.len(),"items":rows,"limit":limit,"offset":offset}}))
    })
}
