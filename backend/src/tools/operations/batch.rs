use super::{file_id, transfer, OperationItem, Operations, Outcome, Undo};
use crate::Result;
use serde::{Deserialize, Serialize};
use std::{
    collections::HashMap,
    fs,
    io::ErrorKind,
    path::{Path, PathBuf},
};

#[derive(Clone, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PlannedChange {
    pub source: PathBuf,
    pub destination: PathBuf,
    pub stamp: Option<String>,
    pub error: Option<String>,
}

fn resolved_location(path: &Path) -> Result<PathBuf> {
    for ancestor in path.ancestors() {
        match fs::symlink_metadata(ancestor) {
            Ok(_) if ancestor == path => return Ok(dunce::canonicalize(path)?),
            Ok(_) => return Ok(dunce::canonicalize(ancestor)?.join(path.strip_prefix(ancestor)?)),
            Err(e) if e.kind() == ErrorKind::NotFound => continue,
            Err(e) => return Err(e.into()),
        }
    }
    Err("Missing destination parent".into())
}

fn case_sensitive(folder: &Path) -> bool {
    #[cfg(target_os = "macos")]
    {
        use std::{ffi::CString, os::unix::ffi::OsStrExt};
        if let Some(path) = folder
            .ancestors()
            .find(|p| p.is_dir())
            .and_then(|p| CString::new(p.as_os_str().as_bytes()).ok())
        {
            return unsafe { libc::pathconf(path.as_ptr(), libc::_PC_CASE_SENSITIVE) != 0 };
        }
    }
    let _ = folder;
    !cfg!(windows)
}

fn comparison_key(path: &Path, parents: &mut HashMap<PathBuf, bool>) -> PathBuf {
    let Some(parent) = path.parent() else {
        return path.into();
    };
    if *parents
        .entry(parent.into())
        .or_insert_with(|| case_sensitive(parent))
    {
        return path.into();
    }
    parent.join(
        path.file_name()
            .unwrap_or_default()
            .to_string_lossy()
            .to_lowercase(),
    )
}

fn inspect(source: &Path, destination: &Path) -> Result<String> {
    if !source.is_absolute() || !destination.is_absolute() || source.parent().is_none() {
        return Err("Expected absolute file paths".into());
    }
    if source == destination {
        return Err("Already at destination".into());
    }
    match fs::symlink_metadata(destination) {
        Ok(_) => {
            let parent = source.parent().ok_or("Missing source parent")?;
            let case_change = source.parent() == destination.parent()
                && !case_sensitive(parent)
                && source
                    .file_name()
                    .and_then(|s| s.to_str())
                    .map(str::to_lowercase)
                    == destination
                        .file_name()
                        .and_then(|s| s.to_str())
                        .map(str::to_lowercase)
                && file_id(source)? == file_id(destination)?;
            if !case_change {
                return Err("Destination already exists".into());
            }
        }
        Err(e) if e.kind() == ErrorKind::NotFound => {}
        Err(e) => return Err(e.into()),
    }
    let parent = destination.parent().ok_or("Missing destination parent")?;
    let actual_parent = resolved_location(parent)?;
    let meta = fs::symlink_metadata(source)?;
    if meta.is_dir() && actual_parent.starts_with(dunce::canonicalize(source)?) {
        return Err("Cannot move a folder inside itself".into());
    }
    let id = file_id(source)?;
    Ok(serde_json::to_string(&(
        id,
        actual_parent,
        dunce::canonicalize(source.parent().unwrap())?,
    ))?)
}

fn create_parents(parent: &Path, undo: &mut Vec<Undo>) -> Result<()> {
    let missing: Vec<_> = parent.ancestors().take_while(|dir| !dir.exists()).collect();
    for dir in missing.into_iter().rev() {
        match fs::create_dir(dir) {
            Ok(()) => undo.push(Undo {
                path: dir.into(),
                original: None,
                id: file_id(dir)?,
                empty_directory: true,
            }),
            Err(e) if e.kind() == ErrorKind::AlreadyExists && dir.is_dir() => {}
            Err(e) => return Err(e.into()),
        }
    }
    Ok(())
}

pub fn preview_changes(pairs: Vec<(PathBuf, PathBuf)>) -> Vec<PlannedChange> {
    let mut targets = HashMap::new();
    let mut sources = HashMap::new();
    let mut parents = HashMap::new();
    for (source, target) in &pairs {
        *sources
            .entry(comparison_key(source, &mut parents))
            .or_insert(0) += 1;
        *targets
            .entry(comparison_key(target, &mut parents))
            .or_insert(0) += 1;
    }
    pairs
        .into_iter()
        .map(|(source, destination)| {
            let result = if targets[&comparison_key(&destination, &mut parents)] > 1
                || sources[&comparison_key(&source, &mut parents)] > 1
            {
                Err("Duplicate source or destination in this batch".into())
            } else {
                inspect(&source, &destination)
            };
            let (stamp, error) = match result {
                Ok(stamp) => (Some(stamp), None),
                Err(e) => (None, Some(e.to_string())),
            };
            PlannedChange {
                source,
                destination,
                stamp,
                error,
            }
        })
        .collect()
}

impl Operations {
    pub fn apply_changes(&self, changes: Vec<PlannedChange>) -> Outcome {
        let mut out = Outcome::default();
        let mut undo = Vec::new();
        for change in changes {
            let result = (|| -> Result<()> {
                let stamp = inspect(&change.source, &change.destination)?;
                if change.error.is_some() || change.stamp.as_deref() != Some(&stamp) {
                    return Err("File or destination changed since preview".into());
                }
                let parent = change
                    .destination
                    .parent()
                    .ok_or("Missing destination parent")?;
                create_parents(parent, &mut undo)?;
                transfer(&change.source, &change.destination, true)?;
                Undo::record(&mut undo, &change.destination, Some(&change.source));
                Ok(())
            })();
            let error = result.err().map(|e| e.to_string());
            if let Some(e) = &error {
                out.errors.push(format!("{}: {e}", change.source.display()));
            } else {
                out.paths.push(change.destination.clone());
            }
            out.items.push(OperationItem {
                source: change.source,
                destination: Some(change.destination),
                error,
            });
        }
        self.finish(out, undo, "agent", "batch_move")
    }
}
