use fenn_core::tools::{
    directory,
    index::FolderIndex,
    operations::{Mutation, Operations},
    search,
    storage::Database,
};
use serde_json::{json, Value};
use std::{fs, path::Path};

fn operations(app_data: &Path) -> Operations {
    let db = Database::new(app_data.to_owned());
    Operations::new(db.clone(), FolderIndex::new(db))
}

#[test]
fn reviewed_batches_skip_conflicts_revalidate_and_undo_by_id_after_restart() {
    use fenn_core::tools::operations::preview_changes;
    let tmp = tempfile::tempdir().unwrap();
    let root = tmp.path();
    let app = root.join("app");
    let a = root.join("a.pdf");
    let b = root.join("b.pdf");
    let taken = root.join("taken.pdf");
    let folder = root.join("archive");
    for file in [&a, &b, &taken] {
        fs::write(file, "original").unwrap();
    }
    let plan = preview_changes(vec![
        (a.clone(), folder.join("a.pdf")),
        (b.clone(), folder.join("b.pdf")),
        (taken.clone(), a.clone()),
    ]);
    assert!(plan[2].error.is_some());
    assert!(!folder.exists());
    let out = operations(&app).apply_changes(plan.into_iter().take(2).collect());
    assert!(out.errors.is_empty(), "{:?}", out.errors);
    let id = out.undo_id.unwrap();
    let conflict = preview_changes(vec![(taken.clone(), root.join("later.pdf"))]);
    fs::write(root.join("later.pdf"), "unrelated").unwrap();
    assert!(!operations(&app).apply_changes(conflict).errors.is_empty());
    assert_eq!(
        fs::read_to_string(root.join("later.pdf")).unwrap(),
        "unrelated"
    );
    let later = operations(&app).apply_changes(preview_changes(vec![(
        taken.clone(),
        root.join("other.pdf"),
    )]));
    assert_ne!(later.undo_id, Some(id));
    let restored = operations(&app).undo(Some(id), "user");
    assert!(restored.errors.is_empty());
    assert!(a.is_file() && b.is_file() && root.join("other.pdf").is_file());
    assert!(!folder.exists());
    assert!(!operations(&app).undo(Some(id), "user").errors.is_empty());
}

#[test]
fn batch_detects_replaced_sources_and_respects_volume_case_rules() {
    use fenn_core::tools::operations::preview_changes;
    let tmp = tempfile::tempdir().unwrap();
    let root = tmp.path();
    let a = root.join("a.txt");
    let b = root.join("b.txt");
    fs::write(&a, "first").unwrap();
    fs::write(&b, "second").unwrap();
    let ops = operations(&root.join("app"));
    let stale_plan = preview_changes(vec![(a.clone(), root.join("moved.txt"))]);
    fs::rename(&a, root.join("original.txt")).unwrap();
    fs::write(&a, "replacement").unwrap();
    assert!(!ops.apply_changes(stale_plan).errors.is_empty());
    assert_eq!(fs::read_to_string(&a).unwrap(), "replacement");
    let case_sensitive = !root.join("A.txt").exists();
    let collision = preview_changes(vec![
        (a.clone(), root.join("name.txt")),
        (b, root.join("NAME.txt")),
    ]);
    assert!(collision
        .iter()
        .all(|item| item.error.is_none() == case_sensitive));
    let rename = ops.apply_changes(preview_changes(vec![(a, root.join("A.txt"))]));
    assert!(rename.errors.is_empty(), "{:?}", rename.errors);
    assert!(fs::read_dir(root)
        .unwrap()
        .flatten()
        .any(|e| e.file_name() == "A.txt"));
    assert!(ops.undo(rename.undo_id, "test").errors.is_empty());
    assert!(fs::read_dir(root)
        .unwrap()
        .flatten()
        .any(|e| e.file_name() == "a.txt"));
}

fn mutate(ops: &mut Operations, request: Value) -> Vec<String> {
    ops.run(
        &serde_json::from_value::<Mutation>(request).unwrap(),
        "test",
    )
    .errors
}
#[test]
fn copying_and_renaming_keep_existing_destinations_and_undo_successful_moves() {
    let temp = tempfile::tempdir().unwrap();
    let root = temp.path();
    let source = root.join("report.csv");
    fs::write(&source, "original").unwrap();
    fs::write(root.join("existing.csv"), "keep").unwrap();
    let app = tempfile::tempdir().unwrap();
    let mut ops = operations(app.path());
    assert!(!mutate(
        &mut ops,
        json!({"action":"rename","paths":[source],"name":"existing.csv"})
    )
    .is_empty());
    assert_eq!(
        fs::read_to_string(root.join("existing.csv")).unwrap(),
        "keep"
    );
    assert!(mutate(
        &mut ops,
        json!({"action":"copy","paths":[source],"directory":root})
    )
    .is_empty());
    assert_eq!(
        fs::read_to_string(root.join("report (1).csv")).unwrap(),
        "original"
    );
    assert!(mutate(
        &mut ops,
        json!({"action":"rename","paths":[source],"name":"new.csv"})
    )
    .is_empty());
    assert!(mutate(&mut ops, json!({"action":"undo"})).is_empty());
    assert!(source.exists());
    assert!(!root.join("new.csv").exists());
}
#[test]
fn rejects_recursive_destinations_and_keeps_links() {
    let tmp = tempfile::tempdir().unwrap();
    let dir = tmp.path().join("a");
    let inside = dir.join("nested");
    fs::create_dir_all(&inside).unwrap();
    let app = tempfile::tempdir().unwrap();
    let mut ops = operations(app.path());
    assert!(!mutate(
        &mut ops,
        json!({"action":"copy","paths":[dir],"directory":inside})
    )
    .is_empty());
    assert!(
        mutate(
            &mut ops,
            json!({"action":"mkdir","directory":dir,"name":"../escaped"})
        )
        .len()
            == 1
    );
    #[cfg(unix)]
    {
        std::os::unix::fs::symlink(&dir, tmp.path().join("link")).unwrap();
        assert!(mutate(
            &mut ops,
            json!({"action":"copy","paths":[tmp.path().join("link")],"directory":tmp.path()})
        )
        .is_empty());
        assert!(fs::symlink_metadata(tmp.path().join("link (1)"))
            .unwrap()
            .is_symlink());
    }
}
#[test]
fn incremental_search_tracks_changes_and_excludes_private_metadata() {
    let tmp = tempfile::tempdir().unwrap();
    let p = tmp.path();
    fs::write(p.join("old.md"), "old").unwrap();
    let app = tempfile::tempdir().unwrap();
    let db = Database::new(app.path().into());
    let index = FolderIndex::new(db.clone());
    index.query(p, json!({})).unwrap();
    let mut ops = Operations::new(db, index.clone());
    assert!(mutate(
        &mut ops,
        json!({"action":"rename","paths":[p.join("old.md")],"name":"new.md"})
    )
    .is_empty());
    let matches = index.query(p, json!({"ext":"md","min_size":2})).unwrap();
    assert_eq!(matches["data"]["count"], 1);
    assert_eq!(matches["data"]["items"][0]["name"], "new.md");
    let found =
        search::listing("glob", p, &json!({"pattern":"**/*.md","show_hidden":true})).unwrap();
    assert_eq!(found["entries"][0]["relative_path"], "new.md");
    assert_eq!(
        search::read_file(&p.join("new.md"), &json!({"offset":1,"max_bytes":1})).unwrap()
            ["content"],
        "l"
    );
}

#[test]
fn metadata_tools_keep_the_flutter_shapes_and_recursive_ranking() {
    let temp = tempfile::tempdir().unwrap();
    let root = temp.path();
    fs::create_dir_all(root.join("docs/nested")).unwrap();
    fs::write(root.join("small.txt"), "one").unwrap();
    fs::write(root.join("docs/nested/big.txt"), "twelve bytes").unwrap();
    let flat = search::listing(
        "ls",
        root,
        &json!({"all":true,"top_k":1,"sort_by":"size","sort_order":"desc"}),
    )
    .unwrap();
    assert_eq!(flat["entries"][0]["relative_path"], "small.txt");
    assert!(flat["entries"][0]["mtime"].as_str().unwrap().ends_with('Z'));
    assert!(flat["entries"][0].get("depth").is_none());
    let ranked = search::listing(
        "ls",
        root,
        &json!({"recursive":true,"top_k":1,"sort_by":"size","sort_order":"desc"}),
    )
    .unwrap();
    assert_eq!(ranked["entries"][0]["bytes"], 12);
    let tree = search::listing("tree", root, &json!({"path":"docs","max_depth":2})).unwrap();
    assert!(tree["entries"]
        .as_array()
        .unwrap()
        .contains(&json!("nested/")));
    assert!(tree["entries"]
        .as_array()
        .unwrap()
        .contains(&json!(std::path::Path::new("nested")
            .join("big.txt")
            .to_string_lossy()
            .replace('\\', "/"))));
    let beyond = search::read_file(&root.join("small.txt"), &json!({"offset":50})).unwrap();
    assert_eq!(beyond["offset"], 3);
    assert_eq!(beyond["read_bytes"], 0);
    assert_eq!(
        directory::selection_size(&[root.to_path_buf()], || false).unwrap(),
        Some(15)
    );
    assert_eq!(
        directory::selection_size(&[root.to_path_buf()], || true).unwrap(),
        None
    );
}

#[test]
fn delimited_previews_decode_gbk_and_gb18030_and_keep_unicode() {
    let temp = tempfile::tempdir().unwrap();
    let csv = temp.path().join("report.CSV");
    let tsv = temp.path().join("names.tsv");
    let text = "日期,金额\n2025/09/03,10.00\n";
    let preview = json!({"preview": true});

    fs::write(
        &csv,
        b"\xc8\xd5\xc6\xda,\xbd\xf0\xb6\xee\n2025/09/03,10.00\n",
    )
    .unwrap();
    assert_eq!(search::read_file(&csv, &preview).unwrap()["content"], text);
    fs::write(&tsv, b"\xd0\xd5\xc3\xfb\t\x954\xb25\n").unwrap();
    assert_eq!(
        search::read_file(&tsv, &preview).unwrap()["content"],
        "姓名\t𠮷\n"
    );

    fs::write(&csv, text).unwrap();
    assert_eq!(search::read_file(&csv, &preview).unwrap()["content"], text);
    fs::write(&csv, format!("\u{feff}{text}")).unwrap();
    assert_eq!(search::read_file(&csv, &preview).unwrap()["content"], text);
    let mut utf16 = vec![0xff, 0xfe];
    utf16.extend(text.encode_utf16().flat_map(u16::to_le_bytes));
    fs::write(&csv, utf16).unwrap();
    assert_eq!(search::read_file(&csv, &preview).unwrap()["content"], text);
}

#[test]
fn delimited_preview_drops_the_last_character_if_the_byte_limit_splits_it() {
    let temp = tempfile::tempdir().unwrap();
    let path = temp.path().join("report.csv");
    for (bytes, max_bytes) in [
        ("日期,金额\n".as_bytes(), 4),
        (&b"\xc8\xd5\xc6\xda,\xbd\xf0\xb6\xee\n"[..], 3),
    ] {
        fs::write(&path, bytes).unwrap();
        let response =
            search::read_file(&path, &json!({"preview": true, "max_bytes": max_bytes})).unwrap();
        assert_eq!(response["content"], "日");
        assert_eq!(response["read_bytes"], max_bytes);
        assert_eq!(response["truncated"], true);
    }
}

#[test]
fn undo_preserves_a_replacement_at_the_same_path() {
    let temp = tempfile::tempdir().unwrap();
    let root = temp.path();
    let app = tempfile::tempdir().unwrap();
    let mut ops = operations(app.path());
    fs::write(root.join("source"), "original").unwrap();
    assert!(mutate(
        &mut ops,
        json!({"action":"rename","paths":[root.join("source")],"name":"result"})
    )
    .is_empty());
    fs::rename(root.join("result"), root.join("moved-elsewhere")).unwrap();
    fs::write(root.join("result"), "replacement").unwrap();
    assert!(!mutate(&mut ops, json!({"action":"undo"})).is_empty());
    assert_eq!(
        fs::read_to_string(root.join("result")).unwrap(),
        "replacement"
    );
    assert!(!root.join("source").exists());
}
