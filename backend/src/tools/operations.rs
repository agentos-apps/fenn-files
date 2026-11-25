use super::{directory::child, index::FolderIndex, storage::Database};
use crate::Result;
use rusqlite::OptionalExtension;
use serde::{Deserialize, Serialize};
use std::{
    fs, io,
    path::{Path, PathBuf},
};

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Mutation {
    pub action: String,
    #[serde(default)]
    pub paths: Vec<PathBuf>,
    pub directory: Option<PathBuf>,
    pub name: Option<String>,
    pub destination: Option<PathBuf>,
}
#[derive(Default, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Outcome {
    pub paths: Vec<PathBuf>,
    pub errors: Vec<String>,
    pub items: Vec<OperationItem>,
    pub can_undo: bool,
    pub undo_id: Option<i64>,
}
#[derive(Serialize)]
pub struct OperationItem {
    pub source: PathBuf,
    pub destination: Option<PathBuf>,
    pub error: Option<String>,
}

#[derive(PartialEq, Serialize, Deserialize)]
struct FileId(u64, u64, Option<std::time::Duration>);
fn file_id(path: &Path) -> io::Result<FileId> {
    let meta = fs::symlink_metadata(path)?;
    let birth = meta
        .created()
        .ok()
        .and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok());
    #[cfg(unix)]
    {
        use std::os::unix::fs::MetadataExt;
        Ok(FileId(meta.dev(), meta.ino(), birth))
    }
    #[cfg(windows)]
    {
        use std::os::windows::{fs::OpenOptionsExt, io::AsRawHandle};
        use windows_sys::Win32::Storage::FileSystem::{
            GetFileInformationByHandle, BY_HANDLE_FILE_INFORMATION, FILE_FLAG_BACKUP_SEMANTICS,
            FILE_FLAG_OPEN_REPARSE_POINT,
        };
        let handle = fs::OpenOptions::new()
            .access_mode(0)
            .custom_flags(FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OPEN_REPARSE_POINT)
            .open(path)?;
        let mut info = BY_HANDLE_FILE_INFORMATION::default();
        if unsafe { GetFileInformationByHandle(handle.as_raw_handle(), &mut info) } == 0 {
            return Err(io::Error::last_os_error());
        }
        let index = u64::from(info.nFileIndexHigh) << 32 | u64::from(info.nFileIndexLow);
        Ok(FileId(u64::from(info.dwVolumeSerialNumber), index, birth))
    }
}
#[derive(Serialize, Deserialize)]
struct Undo {
    path: PathBuf,
    original: Option<PathBuf>,
    id: FileId,
    #[serde(default)]
    empty_directory: bool,
}
impl Undo {
    fn apply(&self) -> Result<()> {
        let current = file_id(&self.path);
        if current
            .as_ref()
            .is_err_and(|e| e.kind() == io::ErrorKind::NotFound)
            && (self.empty_directory
                || self
                    .original
                    .as_ref()
                    .is_some_and(|p| file_id(p).is_ok_and(|id| id == self.id)))
        {
            return Ok(());
        }
        if current? != self.id {
            return Err("The item at this path was replaced after the operation".into());
        }
        if self.empty_directory {
            match fs::remove_dir(&self.path) {
                Err(e) if e.kind() == io::ErrorKind::DirectoryNotEmpty => Ok(()),
                result => Ok(result?),
            }
        } else if let Some(original) = &self.original {
            transfer(&self.path, original, true)
        } else {
            trash_path(&self.path).map(|_| ())
        }
    }
    fn record(history: &mut Vec<Self>, path: &Path, original: Option<&Path>) {
        if let Ok(id) = file_id(path) {
            history.push(Self {
                path: path.into(),
                original: original.map(Path::to_path_buf),
                id,
                empty_directory: false,
            });
        }
    }
}
pub struct Operations {
    database: Database,
    index: FolderIndex,
}
mod batch;
pub use batch::{preview_changes, PlannedChange};

fn available(path: &Path) -> PathBuf {
    if fs::symlink_metadata(path).is_err() {
        return path.into();
    }
    let stem = path.file_stem().unwrap_or_default().to_string_lossy();
    let ext = path
        .extension()
        .map(|e| format!(".{}", e.to_string_lossy()))
        .unwrap_or_default();
    for n in 1.. {
        let p = path.with_file_name(format!("{stem} ({n}){ext}"));
        if fs::symlink_metadata(&p).is_err() {
            return p;
        }
    }
    unreachable!()
}
fn rename_new(from: &Path, to: &Path) -> io::Result<()> {
    #[cfg(target_os = "macos")]
    {
        use std::{ffi::CString, os::unix::ffi::OsStrExt};
        let a = CString::new(from.as_os_str().as_bytes())?;
        let b = CString::new(to.as_os_str().as_bytes())?;
        if unsafe { libc::renamex_np(a.as_ptr(), b.as_ptr(), libc::RENAME_EXCL) } != 0 {
            return Err(io::Error::last_os_error());
        }
        Ok(())
    }
    #[cfg(target_os = "linux")]
    {
        use std::{ffi::CString, os::unix::ffi::OsStrExt};
        let a = CString::new(from.as_os_str().as_bytes())?;
        let b = CString::new(to.as_os_str().as_bytes())?;
        if unsafe {
            libc::renameat2(
                libc::AT_FDCWD,
                a.as_ptr(),
                libc::AT_FDCWD,
                b.as_ptr(),
                libc::RENAME_NOREPLACE,
            )
        } != 0
        {
            return Err(io::Error::last_os_error());
        }
        Ok(())
    }
    #[cfg(windows)]
    {
        use std::os::windows::ffi::OsStrExt;
        #[link(name = "kernel32")]
        extern "system" {
            fn MoveFileW(from: *const u16, to: *const u16) -> i32;
        }
        let a: Vec<_> = from.as_os_str().encode_wide().chain(Some(0)).collect();
        let b: Vec<_> = to.as_os_str().encode_wide().chain(Some(0)).collect();
        if unsafe { MoveFileW(a.as_ptr(), b.as_ptr()) } == 0 {
            return Err(io::Error::last_os_error());
        }
        Ok(())
    }
}
fn copy_tree(from: &Path, to: &Path) -> io::Result<()> {
    let meta = fs::symlink_metadata(from)?;
    if meta.is_symlink() {
        let target = fs::read_link(from)?;
        #[cfg(unix)]
        return std::os::unix::fs::symlink(target, to);
        #[cfg(windows)]
        return if from.is_dir() {
            std::os::windows::fs::symlink_dir(target, to)
        } else {
            std::os::windows::fs::symlink_file(target, to)
        };
    }
    if meta.is_dir() {
        fs::create_dir(to)?;
        for item in fs::read_dir(from)? {
            let item = item?;
            copy_tree(&item.path(), &to.join(item.file_name()))?
        }
        fs::set_permissions(to, meta.permissions())?;
    } else if meta.is_file() {
        fs::copy(from, to)?;
    } else {
        return Err(io::Error::other("Unsupported special file"));
    }
    Ok(())
}
fn remove(path: &Path) -> io::Result<()> {
    if fs::symlink_metadata(path)?.is_dir() {
        fs::remove_dir_all(path)
    } else {
        fs::remove_file(path)
    }
}
fn transfer(from: &Path, to: &Path, moving: bool) -> Result<()> {
    let parent = to.parent().ok_or("Missing destination parent")?;
    if fs::symlink_metadata(from)?.is_dir()
        && fs::canonicalize(parent)?.starts_with(fs::canonicalize(from)?)
    {
        return Err("Cannot place a folder inside itself".into());
    }
    if moving {
        match rename_new(from, to) {
            Ok(()) => return Ok(()),
            Err(e) if e.kind() == io::ErrorKind::CrossesDevices => {}
            Err(e) => return Err(e.into()),
        }
    }
    let staging = tempfile::Builder::new()
        .prefix(".fenn-copy-")
        .tempdir_in(parent)?;
    let staged = staging.path().join("item");
    copy_tree(from, &staged)?;
    rename_new(&staged, to)?;
    if moving {
        remove(from)
            .map_err(|e| format!("Copied to {}, could not remove source: {e}", to.display()))?
    }
    Ok(())
}
fn trash_path(path: &Path) -> Result<Option<PathBuf>> {
    #[cfg(target_os = "macos")]
    {
        use objc2_foundation::{NSFileManager, NSString, NSURL};
        let url = NSURL::fileURLWithPath(&NSString::from_str(path.to_str().ok_or("Invalid path")?));
        let mut trashed = None;
        NSFileManager::defaultManager()
            .trashItemAtURL_resultingItemURL_error(&url, Some(&mut trashed))
            .map_err(|e| e.to_string())?;
        Ok(trashed
            .and_then(|u| u.path())
            .map(|s| PathBuf::from(s.to_string())))
    }
    #[cfg(not(target_os = "macos"))]
    {
        trash::delete(path)?;
        Ok(None)
    }
}
impl Operations {
    pub fn new(database: Database, index: FolderIndex) -> Self {
        Self { database, index }
    }
    pub fn run(&mut self, op: &Mutation, actor: &str) -> Outcome {
        if op.action == "undo" {
            return self.undo(None, actor);
        }
        let mut undo = Vec::new();
        let out = self.apply(op, &mut undo);
        self.finish(out, undo, actor, &op.action)
    }
    pub fn latest_undo(&self) -> Result<Option<i64>> {
        self.database
            .with(|db| Ok(db.query_row("SELECT max(id) FROM undo_groups", [], |row| row.get(0))?))
    }
    fn finish(&self, mut out: Outcome, undo: Vec<Undo>, actor: &str, action: &str) -> Outcome {
        if !undo.is_empty() {
            let saved = self.database.with(|db| {
                let tx = db.transaction()?;
                tx.execute(
                    "INSERT INTO undo_groups(entries) VALUES(?)",
                    [serde_json::to_string(&undo)?],
                )?;
                let id = tx.last_insert_rowid();
                tx.execute("DELETE FROM undo_groups WHERE id <= ?1 - 50", [id])?;
                tx.commit()?;
                Ok(id)
            });
            match saved {
                Ok(id) => out.undo_id = Some(id),
                Err(e) => out.errors.push(format!("Could not save undo: {e}")),
            }
        }
        out.can_undo = self.latest_undo().ok().flatten().is_some();
        let mut changed = Vec::new();
        for item in &out.items {
            if !matches!(action, "create" | "mkdir") {
                changed.push(item.source.clone());
            }
            if let Some(destination) = &item.destination {
                changed.push(destination.clone());
            }
        }
        self.index.mutated(changed);
        if let Err(e) = self.database.record(actor, action, &out.items) {
            out.errors
                .push(format!("Could not save the operation record: {e}"));
        }
        out
    }
    pub fn undo(&self, group: Option<i64>, actor: &str) -> Outcome {
        let mut out = Outcome::default();
        let result = self.database.with(|db| {
            let tx = db.transaction_with_behavior(rusqlite::TransactionBehavior::Immediate)?;
            let saved = tx.query_row("SELECT id,entries FROM undo_groups WHERE id=coalesce(?1,(SELECT max(id) FROM undo_groups))", [group], |r| Ok((r.get::<_, i64>(0)?, r.get::<_, String>(1)?))).optional()?;
            let Some((id, entries)) = saved else { return Err("This operation is no longer available to undo".into()) };
            let mut remaining: Vec<Undo> = serde_json::from_str(&entries)?;
            while let Some(item) = remaining.pop() {
                let result = item.apply();
                out.items.push(OperationItem {
                    source: item.path.clone(),
                    destination: item.original.clone(),
                    error: result.as_ref().err().map(ToString::to_string),
                });
                if let Err(e) = result {
                    out.errors.push(e.to_string());
                    remaining.push(item);
                    break;
                }
            }
            if remaining.is_empty() {
                tx.execute("DELETE FROM undo_groups WHERE id=?", [id])?;
            } else {
                tx.execute("UPDATE undo_groups SET entries=? WHERE id=?", rusqlite::params![serde_json::to_string(&remaining)?,id])?;
                out.undo_id = Some(id);
            }
            tx.commit()?;
            Ok(())
        });
        if let Err(e) = result {
            out.errors.push(e.to_string());
        }
        self.finish(out, Vec::new(), actor, "undo")
    }
    fn apply(&self, op: &Mutation, undo: &mut Vec<Undo>) -> Outcome {
        let mut out = Outcome::default();
        let mut seen = std::collections::HashSet::new();
        let mut sources: Vec<_> = op
            .paths
            .iter()
            .filter(|p| seen.insert(*p))
            .cloned()
            .collect();
        if matches!(op.action.as_str(), "mkdir" | "create") {
            sources = op.directory.iter().cloned().collect();
        }
        if sources.is_empty() {
            out.errors.push("No files selected".into())
        }
        for source in sources {
            match self.one(op, &source, undo) {
                Ok(new_path) => {
                    out.items.push(OperationItem {
                        source: source.clone(),
                        destination: Some(new_path.clone()),
                        error: None,
                    });
                    out.paths.push(if op.action == "trash" {
                        source
                    } else {
                        new_path
                    });
                }
                Err(e) => {
                    out.errors.push(format!("{}: {e}", source.display()));
                    out.items.push(OperationItem {
                        source,
                        destination: None,
                        error: Some(e.to_string()),
                    })
                }
            }
        }
        out
    }
    fn one(&self, op: &Mutation, source: &Path, undo: &mut Vec<Undo>) -> Result<PathBuf> {
        if !source.is_absolute() {
            return Err("Expected an absolute path".into());
        }
        if matches!(op.action.as_str(), "mkdir" | "create") {
            let target = child(source, op.name.as_deref().ok_or("Missing name")?)?;
            if op.action == "mkdir" {
                fs::create_dir(&target)?
            } else {
                fs::OpenOptions::new()
                    .create_new(true)
                    .write(true)
                    .open(&target)?;
            }
            Undo::record(undo, &target, None);
            return Ok(target);
        }
        let parent = source.parent().ok_or("Cannot change a filesystem root")?;
        match op.action.as_str() {
            "trash" => {
                let id = file_id(source)?;
                if let Some(trashed) = trash_path(source)? {
                    undo.push(Undo {
                        path: trashed.clone(),
                        original: Some(source.into()),
                        id,
                        empty_directory: false,
                    });
                    return Ok(trashed);
                }
                Ok(source.into())
            }
            "delete" => {
                remove(source)?;
                Ok(source.into())
            }
            "copy" | "move" | "rename" => {
                let dest = if op.action == "rename" {
                    child(parent, op.name.as_deref().ok_or("Missing name")?)?
                } else if let Some(exact) = &op.destination {
                    exact.clone()
                } else {
                    let dir = op.directory.as_ref().ok_or("Missing destination")?;
                    let dest = dir.join(source.file_name().ok_or("Invalid name")?);
                    if dest == source && op.action == "move" {
                        return Ok(dest);
                    }
                    available(&dest)
                };
                if dest == source {
                    return Ok(dest);
                }
                let moving = op.action != "copy";
                transfer(source, &dest, moving)?;
                Undo::record(undo, &dest, moving.then_some(source));
                Ok(dest)
            }
            _ => Err("Unknown file operation".into()),
        }
    }
}
