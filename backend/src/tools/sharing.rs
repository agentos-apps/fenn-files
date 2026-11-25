use crate::Result;
use serde::Serialize;
use std::{
    fs, io,
    path::{Path, PathBuf},
};

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ShareFile {
    pub file_name: String,
    pub file_path: PathBuf,
    pub size: u64,
}

#[derive(Default, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ShareManifest {
    pub files: Vec<ShareFile>,
    pub total_size: u64,
    pub empty_folders: usize,
    pub skipped_entries: usize,
    pub adjusts_names: bool,
}

fn name(path: &Path) -> Result<&str> {
    path.file_name()
        .and_then(|s| s.to_str())
        .ok_or_else(|| format!("Cannot share this name: {}", path.display()).into())
}

fn at_path<T>(path: &Path, result: io::Result<T>) -> io::Result<T> {
    result.map_err(|e| io::Error::new(e.kind(), format!("{}: {e}", path.display())))
}

impl ShareManifest {
    fn add_file(&mut self, file_path: PathBuf, file_name: String, size: u64) {
        self.total_size += size;
        // AgentOS sanitizes each path component at the receiver.
        self.adjusts_names |= file_name
            .split('/')
            .any(|part| part.starts_with('.') || part.contains("..") || part.contains('\\'));
        self.files.push(ShareFile {
            file_path,
            file_name,
            size,
        });
    }
}

/// TransferKit reads each absolute source path and creates the relative fileName at the receiver.
/// Directory entries have no wire representation, so retain their top-level name in each fileName.
pub fn prepare(paths: Vec<PathBuf>, cancelled: impl Fn() -> bool) -> Result<Option<ShareManifest>> {
    let mut result = ShareManifest::default();
    let mut folders = Vec::new();
    for path in paths {
        if cancelled() {
            return Ok(None);
        }
        if !path.is_absolute() {
            return Err("Expected an absolute share path".into());
        }
        let relative = name(&path)?.to_owned();
        // A directly selected link is an explicit selection. Links encountered inside a folder
        // are not followed, so directory cycles and files outside the selection stay out.
        let meta = at_path(&path, fs::metadata(&path))?;
        if meta.is_dir() {
            folders.push((path, relative));
        } else if meta.is_file() {
            result.add_file(path, relative, meta.len());
        } else {
            result.skipped_entries += 1;
        }
    }
    while let Some((folder, relative)) = folders.pop() {
        if cancelled() {
            return Ok(None);
        }
        let mut empty = true;
        for entry in at_path(&folder, fs::read_dir(&folder))? {
            if cancelled() {
                return Ok(None);
            }
            let entry = at_path(&folder, entry)?;
            empty = false;
            let path = entry.path();
            let meta = at_path(&path, entry.metadata())?;
            let child = format!("{relative}/{}", name(&path)?);
            if meta.is_dir() {
                folders.push((path, child));
            } else if meta.is_file() {
                result.add_file(path, child, meta.len());
            } else {
                result.skipped_entries += 1;
            }
        }
        if empty {
            result.empty_folders += 1;
        }
    }
    Ok(Some(result))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn mixes_folders_and_files_in_one_manifest_with_root_relative_names() {
        let dir = tempfile::tempdir().unwrap();
        let root = dir.path().join("模型列表");
        let other = dir.path().join("备份");
        let loose = dir.path().join("模型列表.zip");
        for location in [
            root.join("一"),
            root.join("二"),
            root.join("空"),
            other.clone(),
        ] {
            fs::create_dir_all(location).unwrap();
        }
        for (path, data) in [
            (root.join("一/config.json"), "abc"),
            (root.join("二/config.json"), "defg"),
            (other.join("zero.dat"), ""),
            (loose.clone(), "zip"),
        ] {
            fs::write(path, data).unwrap();
        }
        #[cfg(unix)]
        {
            std::os::unix::fs::symlink(&root, root.join("cycle")).unwrap();
            std::os::unix::fs::symlink(&loose, root.join("external")).unwrap();
        }
        let share = prepare(vec![root, loose, other], || false)
            .unwrap()
            .unwrap();
        assert_eq!(share.empty_folders, 1);
        assert_eq!(share.total_size, 10);
        assert!(!share.adjusts_names);
        #[cfg(unix)]
        assert_eq!(share.skipped_entries, 2);
        let mut names: Vec<_> = share
            .files
            .iter()
            .map(|file| {
                assert_eq!(file.file_path, dir.path().join(&file.file_name));
                assert_eq!(file.size, fs::metadata(&file.file_path).unwrap().len());
                file.file_name.as_str()
            })
            .collect();
        names.sort_unstable();
        assert_eq!(
            names,
            [
                "备份/zero.dat",
                "模型列表.zip",
                "模型列表/一/config.json",
                "模型列表/二/config.json"
            ]
        );
    }

    #[test]
    fn empty_and_interrupted_scans_never_offer_a_partial_transfer() {
        let dir = tempfile::tempdir().unwrap();
        let empty = dir.path().join("empty");
        fs::create_dir(&empty).unwrap();
        let selection = vec![empty.clone()];
        let share = prepare(selection.clone(), || false).unwrap().unwrap();
        assert!(share.files.is_empty());
        assert_eq!(share.empty_folders, 1);
        let calls = std::cell::Cell::new(0);
        assert!(prepare(selection, || {
            calls.set(calls.get() + 1);
            calls.get() >= 2
        })
        .unwrap()
        .is_none());
        fs::write(empty.join(".example"), b"").unwrap();
        assert!(
            prepare(vec![empty.clone()], || false)
                .unwrap()
                .unwrap()
                .adjusts_names
        );
        assert!(prepare(vec![empty, dir.path().join("missing")], || false).is_err());
    }
}
