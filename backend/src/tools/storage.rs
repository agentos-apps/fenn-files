use super::{directory::millis, operations::OperationItem};
use crate::Result;
use rusqlite::{params, Connection, OptionalExtension, TransactionBehavior};
use serde::Deserialize;
use serde_json::{json, Value};
use std::{
    fs,
    path::{Path, PathBuf},
    sync::{Arc, Mutex},
    time::{Duration, SystemTime},
};

/// Opening the application database is deferred to the first background request.
#[derive(Clone)]
pub struct Database(Arc<Inner>);

struct Inner {
    directory: PathBuf,
    connection: Mutex<Option<Connection>>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct PreferencesPatch {
    theme: Option<String>,
    language: Option<String>,
    hidden: Option<bool>,
    home: Option<String>,
    left_width: Option<f64>,
    right_width: Option<f64>,
    folders_collapsed: Option<bool>,
    favorites_collapsed: Option<bool>,
    model_id: Option<String>,
    nearby_visible: Option<bool>,
    calculate_folder_sizes: Option<bool>,
    favorites: Option<Vec<String>>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct ViewPatch {
    view_mode: Option<String>,
    list_sort_column: Option<String>,
    list_sort_ascending: Option<bool>,
}

impl Database {
    pub fn new(app_data: PathBuf) -> Self {
        Self(Arc::new(Inner {
            directory: app_data,
            connection: Mutex::new(None),
        }))
    }

    pub(crate) fn with<T>(&self, work: impl FnOnce(&mut Connection) -> Result<T>) -> Result<T> {
        let mut slot = self
            .0
            .connection
            .lock()
            .map_err(|_| "Database connection unavailable")?;
        if slot.is_none() {
            fs::create_dir_all(&self.0.directory)?;
            let mut conn = Connection::open(self.0.directory.join("app.db"))?;
            conn.busy_timeout(Duration::from_secs(5))?;
            conn.execute_batch(
                "PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL; PRAGMA foreign_keys=ON;",
            )?;
            let tx = conn.transaction_with_behavior(TransactionBehavior::Immediate)?;
            tx.execute_batch(include_str!("schema.sql"))?;
            if !tx.column_exists(None, "preferences", "nearby_visible")? {
                tx.execute_batch(
                    "ALTER TABLE preferences ADD COLUMN nearby_visible INTEGER NOT NULL DEFAULT 0",
                )?;
            }
            if !tx.column_exists(None, "preferences", "calculate_folder_sizes")? {
                tx.execute_batch(
                    "ALTER TABLE preferences ADD COLUMN calculate_folder_sizes INTEGER NOT NULL DEFAULT 0",
                )?;
            }
            tx.commit()?;
            *slot = Some(conn);
        }
        work(slot.as_mut().expect("initialized database"))
    }

    pub fn is_database_file(&self, path: &Path) -> bool {
        let name = path.file_name().and_then(|n| n.to_str());
        matches!(
            name,
            Some("app.db" | "app.db-wal" | "app.db-shm" | "app.db-journal")
        ) && path.parent().is_some_and(|parent| {
            parent == self.0.directory
                || dunce::canonicalize(&self.0.directory).is_ok_and(|dir| dir == parent)
        })
    }

    pub fn preferences(&self) -> Result<Value> {
        self.with(|db| {
            let tx = db.transaction()?;
            let mut values = tx.query_row(
                "SELECT theme, language, show_hidden, home, left_width, right_width,
                        folders_collapsed, favorites_collapsed, model_id, nearby_visible, calculate_folder_sizes
                 FROM preferences WHERE id = 1",
                [],
                |r| Ok(json!({
                    "theme": r.get::<_, String>(0)?,
                    "language": r.get::<_, String>(1)?,
                    "hidden": r.get::<_, bool>(2)?,
                    "home": r.get::<_, String>(3)?,
                    "leftWidth": r.get::<_, f64>(4)?,
                    "rightWidth": r.get::<_, f64>(5)?,
                    "foldersCollapsed": r.get::<_, bool>(6)?,
                    "favoritesCollapsed": r.get::<_, bool>(7)?,
                    "modelId": r.get::<_, String>(8)?,
                    "nearbyVisible": r.get::<_, bool>(9)?,
                    "calculateFolderSizes": r.get::<_, bool>(10)?,
                })),
            )?;
            let favorites = tx.prepare("SELECT path FROM favorites ORDER BY position")?
                .query_map([], |r| r.get::<_, String>(0))?
                .collect::<rusqlite::Result<Vec<_>>>()?;
            values["favorites"] = json!(favorites);
            tx.commit()?;
            Ok(values)
        })
    }

    pub fn save_preferences(&self, patch: PreferencesPatch) -> Result<()> {
        self.with(|db| {
            let tx = db.transaction()?;
            tx.execute(
                "UPDATE preferences SET theme = coalesce(?1,theme), language = coalesce(?2,language),
                    show_hidden = coalesce(?3,show_hidden), home = coalesce(?4,home),
                    left_width = coalesce(?5,left_width), right_width = coalesce(?6,right_width),
                    folders_collapsed = coalesce(?7,folders_collapsed), favorites_collapsed = coalesce(?8,favorites_collapsed),
                    model_id = coalesce(?9,model_id), nearby_visible = coalesce(?10,nearby_visible),
                    calculate_folder_sizes = coalesce(?11,calculate_folder_sizes) WHERE id = 1",
                params![patch.theme, patch.language, patch.hidden, patch.home, patch.left_width,
                        patch.right_width, patch.folders_collapsed, patch.favorites_collapsed, patch.model_id,
                        patch.nearby_visible, patch.calculate_folder_sizes],
            )?;
            if let Some(favorites) = patch.favorites {
                tx.execute("DELETE FROM favorites", [])?;
                let mut insert = tx.prepare_cached("INSERT OR IGNORE INTO favorites(position, path) VALUES(?, ?)")?;
                for (position, path) in favorites.iter().enumerate() {
                    insert.execute(params![position, path])?;
                }
            }
            tx.commit()?;
            Ok(())
        })
    }

    pub fn view(&self, folder: &Path) -> Result<Option<Value>> {
        let path = dunce::canonicalize(folder)?;
        self.with(|db| {
            let view = db
                .query_row(
                    "SELECT mode, sort_column, ascending FROM folder_views WHERE folder = ?",
                    [path.to_string_lossy()],
                    |r| {
                        Ok(json!({
                            "viewMode": r.get::<_, String>(0)?,
                            "listSortColumn": r.get::<_, String>(1)?,
                            "listSortAscending": r.get::<_, bool>(2)?,
                        }))
                    },
                )
                .optional()?;
            Ok(view)
        })
    }

    pub fn save_view(&self, folder: &Path, view: ViewPatch) -> Result<()> {
        let path = dunce::canonicalize(folder)?;
        self.with(|db| {
            let tx = db.transaction()?;
            tx.execute("INSERT OR IGNORE INTO folder_views(folder) VALUES(?)", [path.to_string_lossy()])?;
            tx.execute(
                "UPDATE folder_views SET mode = coalesce(?1,mode), sort_column = coalesce(?2,sort_column),
                     ascending = coalesce(?3,ascending) WHERE folder = ?4",
                params![view.view_mode, view.list_sort_column, view.list_sort_ascending, path.to_string_lossy()],
            )?;
            tx.commit()?;
            Ok(())
        })
    }

    pub fn record(&self, actor: &str, action: &str, items: &[OperationItem]) -> Result<()> {
        if items.is_empty() {
            return Ok(());
        }
        self.with(|db| {
            let tx = db.transaction()?;
            let now = millis(SystemTime::now());
            {
                let mut insert = tx.prepare_cached(
                    "INSERT INTO operations(ts_ms, folder, actor, action, source, destination, error)
                     VALUES(?, ?, ?, ?, ?, ?, ?)",
                )?;
                for item in items {
                    let folder = if matches!(action, "create" | "mkdir") {
                        item.source.as_path()
                    } else {
                        item.source.parent().unwrap_or(&item.source)
                    };
                    insert.execute(params![
                        now, folder.to_string_lossy(), actor, action,
                        item.source.to_string_lossy(),
                        item.destination.as_ref().map(|p| p.to_string_lossy()), item.error,
                    ])?;
                }
            }
            tx.commit()?;
            Ok(())
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn existing_preferences_default_to_no_folder_sizes_and_keep_the_saved_choice() {
        let path = tempfile::tempdir().unwrap();
        let app_data = path.path().to_owned();
        {
            let old = Connection::open(app_data.join("app.db")).unwrap();
            old.execute_batch(include_str!("schema.sql")).unwrap();
            old.execute_batch(
                "ALTER TABLE preferences DROP COLUMN calculate_folder_sizes;
                 UPDATE preferences SET show_hidden = 1 WHERE id = 1;",
            )
            .unwrap();
        }

        let db = Database::new(app_data.clone());
        let prefs = db.preferences().unwrap();
        assert_eq!(prefs["calculateFolderSizes"], false);
        assert_eq!(prefs["hidden"], true);
        db.save_preferences(serde_json::from_value(json!({"calculateFolderSizes": true})).unwrap())
            .unwrap();
        drop(db);

        let prefs = Database::new(app_data).preferences().unwrap();
        assert_eq!(prefs["calculateFolderSizes"], true);
        assert_eq!(prefs["hidden"], true);
    }
}
