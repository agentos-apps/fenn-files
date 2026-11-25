use super::*;
use serde_json::json;

#[test]
fn late_snapshots_cannot_overwrite_newer_changes_or_a_replacement_watch() {
    let temp = tempfile::tempdir().unwrap();
    let folder = temp.path().join("files");
    fs::create_dir(&folder).unwrap();
    fs::write(folder.join("old"), "old").unwrap();
    let db = Database::new(temp.path().join("app-data"));
    let mut worker = Worker {
        db,
        folders: HashMap::new(),
        pending: HashMap::new(),
    };
    worker.handle(Event::Start(folder.clone(), 1));
    worker.handle(Event::Begin(folder.clone(), 2));
    let stale = Arc::new(directory::list(&folder).unwrap());
    let before = Stamp::read(&folder).unwrap();
    fs::rename(folder.join("old"), folder.join("new")).unwrap();
    worker.handle(Event::Changed {
        folder: folder.clone(),
        id: 1,
        names: vec!["old".into(), "new".into()],
        rescan: false,
    });
    worker.flush(&folder).unwrap();
    worker.handle(Event::Snapshot {
        folder: folder.clone(),
        id: 2,
        rows: stale.clone(),
        stamp: before,
    });
    // Check the persisted snapshot itself, before a query could repair it from disk.
    let result = rows::query(&worker.db, &folder, &json!({})).unwrap();
    assert_eq!(result["data"]["count"], 1);
    assert_eq!(result["data"]["items"][0]["name"], "new");

    worker.handle(Event::Begin(folder.clone(), 3));
    worker.handle(Event::Start(folder.clone(), 4));
    worker.handle(Event::Stop(folder.clone(), 1));
    worker.handle(Event::Snapshot {
        folder: folder.clone(),
        id: 3,
        rows: stale,
        stamp: Stamp::read(&folder).unwrap(),
    });
    assert!(worker.folders[&folder].baseline.is_none());
    worker.query(&folder, &json!({})).unwrap();
    worker.handle(Event::Changed {
        folder: folder.clone(),
        id: 4,
        names: vec![],
        rescan: true,
    });
    fs::write(folder.join("new"), "replacement contents").unwrap();
    let result = worker.query(&folder, &json!({})).unwrap();
    assert_eq!(result["data"]["items"][0]["size"], 20);
}

#[test]
fn known_operations_update_closed_folders_and_prune_only_removed_subtrees() {
    let temp = tempfile::tempdir().unwrap();
    let root = dunce::canonicalize(temp.path()).unwrap().join("files");
    let removed = root.join("a[%]");
    let sibling = root.join("a[%]-other");
    for dir in [&removed, &sibling] {
        fs::create_dir_all(dir.join("nested")).unwrap();
        fs::write(dir.join("nested/item"), "test").unwrap();
    }
    let db = Database::new(temp.path().join("app"));
    let mut worker = Worker {
        db,
        folders: HashMap::new(),
        pending: HashMap::new(),
    };
    for folder in [&root, &removed.join("nested"), &sibling.join("nested")] {
        worker.query(folder, &json!({})).unwrap();
    }
    assert!(worker.folders.is_empty());
    fs::remove_dir_all(&removed).unwrap();
    fs::write(root.join("added"), "new").unwrap();
    worker.mutated(vec![removed.clone(), root.join("added")]);
    worker.flush(&root).unwrap();
    assert_eq!(
        rows::query(&worker.db, &root, &json!({"name_contains":"added"})).unwrap()["data"]["count"],
        1
    );
    assert_eq!(
        rows::query(&worker.db, &removed.join("nested"), &json!({})).unwrap()["data"]["count"],
        0
    );
    assert_eq!(
        rows::query(&worker.db, &sibling.join("nested"), &json!({})).unwrap()["data"]["count"],
        1
    );
}
