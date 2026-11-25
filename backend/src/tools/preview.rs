use crate::Result;
use serde_json::{json, Value};
use std::{fs, path::Path};

pub fn zip(path: &Path) -> Result<Value> {
    let mut archive = zip::ZipArchive::new(fs::File::open(path)?)?;
    let mut items = Vec::new();
    let mut size = 0u64;
    for i in 0..archive.len() {
        let e = archive.by_index_raw(i)?;
        size = size.saturating_add(e.size());
        if i < 1000 {
            items.push(json!({"name":e.name(),"size":e.size(),"directory":e.is_dir()}));
        }
    }
    Ok(json!({"total":archive.len(),"size":size,"items":items}))
}
