use fenn_core::{
    tools::{
        directory,
        index::FolderIndex,
        operations::{Mutation, Operations},
        storage::Database,
    },
    Result,
};
use serde_json::json;
use std::{
    fs,
    hint::black_box,
    time::{Duration, Instant},
};

fn median(mut work: impl FnMut() -> Result<()>) -> Result<f64> {
    let mut samples = Vec::new();
    for run in 0..11 {
        let start = Instant::now();
        work()?;
        if run >= 2 {
            samples.push(start.elapsed());
        }
    }
    samples.sort();
    Ok(ms(samples[4]))
}
fn ms(d: Duration) -> f64 {
    d.as_secs_f64() * 1000.
}

fn main() -> Result<()> {
    for count in [1_000, 10_000] {
        let temp = tempfile::tempdir()?;
        let folder = temp.path().join("files");
        fs::create_dir(&folder)?;
        for number in 0..count {
            fs::File::create(folder.join(format!("item-{number:05}.txt")))?;
        }
        let db = Database::new(temp.path().join("app-data"));
        let index = FolderIndex::new(db.clone());
        let target = format!("item-{:05}", count - 1);
        let filter = json!({"name_contains":target,"limit":10});
        let start = Instant::now();
        assert_eq!(index.query(&folder, filter.clone())?["data"]["count"], 1);
        let first = ms(start.elapsed());
        let query = median(|| {
            assert_eq!(index.query(&folder, filter.clone())?["data"]["count"], 1);
            Ok(())
        })?;
        let list = median(|| {
            let mut rows = directory::list(&folder)?;
            rows.sort_by_cached_key(|r| (!r.is_dir(), r.0.to_lowercase()));
            assert_eq!(black_box(rows).len(), count);
            Ok(())
        })?;
        let mut ops = Operations::new(db, index.clone());
        let mut original = true;
        let delta = median(|| {
            let (from, to) = if original {
                ("item-00000.txt", "updated.txt")
            } else {
                ("updated.txt", "item-00000.txt")
            };
            original = !original;
            let op: Mutation = serde_json::from_value(
                json!({"action":"rename","paths":[folder.join(from)],"name":to}),
            )?;
            let result = ops.run(&op, "bench");
            assert!(result.errors.is_empty(), "{:?}", result.errors);
            assert_eq!(
                index.query(&folder, json!({"name_contains":to,"limit":1}))?["data"]["count"],
                1
            );
            Ok(())
        })?;
        println!("{count:>5} files | initial index + query {first:.2} ms | warm filtered query {query:.2} ms | read + name sort {list:.2} ms | rename + log + indexed query {delta:.2} ms");
    }
    Ok(())
}
