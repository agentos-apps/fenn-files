use fenn_core::tools::{
    index::FolderIndex,
    operations::{Mutation, Operations},
    storage::Database,
};
use rusqlite::Connection;
use serde_json::{json, Value};
use std::{
    fs,
    path::Path,
    thread,
    time::{Duration, Instant},
};

fn query(index: &FolderIndex, dir: &Path, filter: Value) -> Vec<Value> {
    index.query(dir, filter).unwrap()["data"]["items"]
        .as_array()
        .unwrap()
        .clone()
}
fn run(ops: &mut Operations, actor: &str, op: Value) {
    let op: Mutation = serde_json::from_value(op).unwrap();
    let result = ops.run(&op, actor);
    assert!(result.errors.is_empty(), "{:?}", result.errors);
}

#[test]
fn a_single_app_database_persists_preferences_views_files_and_history() {
    let tmp = tempfile::tempdir().unwrap();
    let app = tmp.path().join("app-data");
    let a = tmp.path().join("a");
    let b = tmp.path().join("b");
    let old = a.join(".fenn");
    fs::create_dir_all(&old).unwrap();
    fs::create_dir(&b).unwrap();
    fs::write(old.join("fenn.db"), "legacy index").unwrap();
    let old_view = br#"{"viewMode":"grid","listSortColumn":"size","listSortAscending":false}"#;
    fs::write(old.join("folder_view_state.json"), old_view).unwrap();
    fs::write(a.join("same.txt"), "a").unwrap();
    fs::write(b.join("same.txt"), "other").unwrap();
    let db = Database::new(app.clone());
    assert_eq!(db.view(&a).unwrap(), None);
    assert_eq!(db.preferences().unwrap()["theme"], "system");
    db.save_preferences(serde_json::from_value(json!({"theme":"dark","favorites":[b,a]})).unwrap())
        .unwrap();
    db.save_preferences(serde_json::from_value(json!({"modelId":"local model"})).unwrap())
        .unwrap();
    db.save_view(
        &a,
        serde_json::from_value(json!({"listSortColumn":"size","listSortAscending":false})).unwrap(),
    )
    .unwrap();
    db.save_view(
        &a,
        serde_json::from_value(json!({"viewMode":"grid"})).unwrap(),
    )
    .unwrap();
    let index = FolderIndex::new(db.clone());
    assert_eq!(query(&index, &a, json!({})).len(), 1);
    assert_eq!(query(&index, &b, json!({}))[0]["size"], 5);
    let mut ops = Operations::new(db.clone(), index.clone());
    run(
        &mut ops,
        "agent",
        json!({"action":"create","directory":a,"name":"new.txt"}),
    );
    run(
        &mut ops,
        "user",
        json!({"action":"move","paths":[a.join("new.txt")],"directory":b}),
    );
    assert_eq!(query(&index, &a, json!({"name_contains":"new"})).len(), 0);
    assert_eq!(query(&index, &b, json!({"name_contains":"new"})).len(), 1);
    run(&mut ops, "user", json!({"action":"undo"}));
    let failed = ops.run(
        &serde_json::from_value(json!({"action":"create","directory":a,"name":"same.txt"}))
            .unwrap(),
        "user",
    );
    assert_eq!(failed.errors.len(), 1);
    drop(ops);
    drop(index);
    drop(db);
    let reopened = Database::new(app.clone());
    let p = reopened.preferences().unwrap();
    assert_eq!(p["theme"], "dark");
    assert_eq!(p["modelId"], "local model");
    assert_eq!(p["favorites"], json!([b, a]));
    assert_eq!(
        reopened.view(&a).unwrap(),
        Some(json!({"viewMode":"grid","listSortColumn":"size","listSortAscending":false}))
    );
    assert_eq!(reopened.view(&b).unwrap(), None);
    let inspect = Connection::open(app.join("app.db")).unwrap();
    let history: Vec<_> = inspect
        .prepare("SELECT actor,action,error IS NOT NULL FROM operations ORDER BY id")
        .unwrap()
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, bool>(2)?,
            ))
        })
        .unwrap()
        .collect::<rusqlite::Result<_>>()
        .unwrap();
    assert_eq!(
        history,
        vec![
            ("agent".into(), "create".into(), false),
            ("user".into(), "move".into(), false),
            ("user".into(), "undo".into(), false),
            ("user".into(), "create".into(), true)
        ]
    );
    let index = FolderIndex::new(reopened);
    assert_eq!(query(&index, &a, json!({})).len(), 2);
    assert_eq!(query(&index, &b, json!({})).len(), 1);
    assert_eq!(fs::read(old.join("fenn.db")).unwrap(), b"legacy index");
    assert_eq!(
        fs::read(old.join("folder_view_state.json")).unwrap(),
        old_view
    );
    assert_eq!(fs::read_dir(&old).unwrap().count(), 2);
    assert!(!b.join(".fenn").exists());
}

#[test]
fn external_events_update_only_changed_rows_and_ignore_the_app_database() {
    let tmp = tempfile::tempdir().unwrap();
    let dir = tmp.path().join("files");
    let app = tmp.path().join("app");
    fs::create_dir(&dir).unwrap();
    fs::write(dir.join("same"), "a").unwrap();
    fs::write(dir.join("stable"), "stable").unwrap();
    let db = Database::new(app.clone());
    let index = FolderIndex::new(db.clone());
    assert_eq!(query(&index, &dir, json!({})).len(), 2);
    let inspect = Connection::open(app.join("app.db")).unwrap();
    inspect
        .execute("UPDATE files SET indexed_at_ms=17", [])
        .unwrap();
    // Editing a child's contents does not change the directory mtime; the native watcher must supply the delta.
    fs::write(dir.join("same"), "longer").unwrap();
    let deadline = Instant::now() + Duration::from_secs(8);
    loop {
        if query(&index, &dir, json!({"name_contains":"same"}))[0]["size"] == 6 {
            break;
        }
        assert!(Instant::now() < deadline, "native change was not indexed");
        thread::sleep(Duration::from_millis(20));
    }
    fs::rename(dir.join("same"), dir.join("different")).unwrap();
    assert_eq!(
        query(&index, &dir, json!({"name_contains":"different"})).len(),
        1
    );
    fs::remove_file(dir.join("different")).unwrap();
    index.list(&dir).unwrap();
    let rows = query(&index, &dir, json!({}));
    assert_eq!(rows.len(), 1);
    assert_eq!(rows[0]["indexed_at_ms"], 17);
    fs::write(app.join("visible"), "ok").unwrap();
    let self_rows = query(&index, &app, json!({}));
    assert_eq!(self_rows.len(), 1);
    assert_eq!(self_rows[0]["name"], "visible");
    assert!(!dir.join(".fenn").exists());
}
