use serde::{Deserialize, Serialize};
use std::{
    fs, io,
    path::{Path, PathBuf},
    time::{SystemTime, UNIX_EPOCH},
};

/// Finder alias (macOS); link bits are usually also set.
pub const KIND_ALIAS: u8 = 4;
/// Shell `.lnk` (Windows); link bits are usually also set.
pub const KIND_SHORTCUT: u8 = 8;

/// Compact wire format: name, kind (file, directory, link, directory link, alias/shortcut bits), bytes, birth and modification times, optional icon hint (target basename).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Entry(pub String, pub u8, pub u64, pub i64, pub i64, #[serde(default)] pub String);

impl Entry {
    pub fn is_dir(&self) -> bool {
        self.1 & 1 != 0
    }
}

pub fn millis(time: SystemTime) -> i64 {
    match time.duration_since(UNIX_EPOCH) {
        Ok(d) => d.as_millis() as i64,
        Err(e) => -(e.duration().as_millis() as i64),
    }
}

pub fn entry(path: &Path) -> io::Result<Entry> {
    let name = path
        .file_name()
        .unwrap_or(path.as_os_str())
        .to_str()
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidData, "Filename is not UTF-8"))?;
    let metadata = fs::symlink_metadata(path)?;
    let link = metadata.is_symlink();
    let directory = metadata.is_dir() || link && path.is_dir();
    let size = if directory { 0 } else { metadata.len() };
    let kind = u8::from(directory) | (u8::from(link) << 1);
    #[cfg(target_os = "macos")]
    let (kind, icon) = crate::tools::macos_alias::enrich_kind_and_icon(path, kind, size);
    #[cfg(windows)]
    let (kind, icon) = crate::tools::windows_lnk::enrich_kind_and_icon(path, kind, size);
    #[cfg(not(any(target_os = "macos", windows)))]
    let icon = String::new();
    Ok(Entry(
        name.into(),
        kind,
        size,
        metadata.created().map(millis).unwrap_or(0),
        metadata.modified().map(millis).unwrap_or(0),
        icon,
    ))
}

pub fn named_entry(folder: &Path, name: &str) -> io::Result<Option<Entry>> {
    match entry(&child(folder, name)?) {
        Ok(row) => Ok(Some(row)),
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(None),
        Err(e) => Err(e),
    }
}

pub fn list(path: &Path) -> io::Result<Vec<Entry>> {
    #[cfg(target_os = "macos")]
    if let Ok(entries) = bulk::list(path) {
        return Ok(entries);
    }
    let mut entries = Vec::new();
    for item in fs::read_dir(path)? {
        let item = item?;
        if let Ok(row) = entry(&item.path()) {
            entries.push(row);
        }
    }
    Ok(entries)
}

/// Walk only while the inspector is showing these paths. Never follow directory links.
pub fn selection_size(paths: &[PathBuf], cancelled: impl Fn() -> bool) -> io::Result<Option<u64>> {
    let mut total = 0u64;
    let mut folders = Vec::new();
    for path in paths {
        let access = resolve_navigation_path(path);
        if access.is_dir() {
            folders.push(access);
        } else if let Ok(info) = fs::metadata(&access) {
            total = total.saturating_add(info.len());
        }
    }
    while let Some(path) = folders.pop() {
        if cancelled() {
            return Ok(None);
        }
        for entry in list(&path)? {
            if entry.0 == ".fenn" {
                continue;
            }
            if entry.1 & 1 != 0 {
                folders.push(path.join(entry.0))
            } else {
                total = total.saturating_add(entry.2)
            }
        }
    }
    Ok(Some(total))
}

pub fn resolve_navigation_path(path: &Path) -> PathBuf {
    #[cfg(target_os = "macos")]
    return crate::tools::macos_alias::resolve_for_navigation(path);
    #[cfg(windows)]
    return crate::tools::windows_lnk::resolve_for_navigation(path);
    #[cfg(not(any(target_os = "macos", windows)))]
    path.to_path_buf()
}

pub fn child(parent: &Path, name: &str) -> io::Result<PathBuf> {
    let mut components = Path::new(name).components();
    if !matches!(components.next(), Some(std::path::Component::Normal(n)) if n == name)
        || components.next().is_some()
    {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "Enter a single file or folder name",
        ));
    }
    Ok(parent.join(name))
}

#[cfg(target_os = "macos")]
mod bulk {
    use super::*;
    use std::os::fd::AsRawFd;
    const NAME: u32 = 0x1;
    const TYPE: u32 = 0x8;
    const CREATED: u32 = 0x200;
    const MODIFIED: u32 = 0x400;
    const RETURNED: u32 = 0x80000000;
    const DATA_LENGTH: u32 = 0x200;
    fn invalid() -> io::Error {
        io::Error::new(
            io::ErrorKind::InvalidData,
            "Invalid directory attribute record",
        )
    }
    fn word<const N: usize>(b: &[u8], at: usize) -> io::Result<[u8; N]> {
        b.get(at..at.checked_add(N).ok_or_else(invalid)?)
            .ok_or_else(invalid)?
            .try_into()
            .map_err(|_| invalid())
    }
    fn time(b: &[u8], at: usize) -> io::Result<i64> {
        Ok(i64::from_ne_bytes(word(b, at)?)
            .saturating_mul(1000)
            .saturating_add(i64::from_ne_bytes(word(b, at + 8)?) / 1_000_000))
    }
    pub fn list(path: &Path) -> io::Result<Vec<Entry>> {
        let dir = fs::File::open(path)?;
        let mut attrs = libc::attrlist {
            bitmapcount: 5,
            reserved: 0,
            commonattr: RETURNED | NAME | TYPE | CREATED | MODIFIED,
            volattr: 0,
            dirattr: 0,
            fileattr: DATA_LENGTH,
            forkattr: 0,
        };
        let mut buffer = vec![0u8; 128 * 1024];
        let mut entries = Vec::new();
        loop {
            // Darwin packs records on four-byte boundaries. Decode from slices instead of casting an unaligned struct.
            let count = unsafe {
                libc::getattrlistbulk(
                    dir.as_raw_fd(),
                    (&mut attrs as *mut libc::attrlist).cast(),
                    buffer.as_mut_ptr().cast(),
                    buffer.len(),
                    8,
                )
            };
            if count < 0 {
                return Err(io::Error::last_os_error());
            }
            if count == 0 {
                break;
            }
            let mut tail = buffer.as_slice();
            for _ in 0..count {
                let len = u32::from_ne_bytes(word(tail, 0)?) as usize;
                let row = tail.get(..len).ok_or_else(invalid)?;
                tail = tail.get(len..).ok_or_else(invalid)?;
                let common = u32::from_ne_bytes(word(row, 4)?);
                if common & (NAME | TYPE) != NAME | TYPE {
                    return Err(invalid());
                }
                let name_offset = 24usize
                    .checked_add_signed(i32::from_ne_bytes(word(row, 24)?) as isize)
                    .ok_or_else(invalid)?;
                let name_len = u32::from_ne_bytes(word(row, 28)?) as usize;
                let raw = row
                    .get(name_offset..name_offset.checked_add(name_len).ok_or_else(invalid)?)
                    .ok_or_else(invalid)?;
                let Ok(name) = std::str::from_utf8(raw.strip_suffix(&[0]).unwrap_or(raw)) else {
                    continue;
                };
                let kind = match u32::from_ne_bytes(word(row, 32)?) {
                    2 => 1,
                    5 => {
                        if path.join(name).is_dir() {
                            3
                        } else {
                            2
                        }
                    }
                    _ => 0,
                };
                let file = u32::from_ne_bytes(word(row, 16)?);
                let size = if kind & 1 == 0 && file & DATA_LENGTH != 0 {
                    i64::from_ne_bytes(word(row, 68)?).max(0) as u64
                } else {
                    0
                };
                let created = if common & CREATED != 0 {
                    time(row, 36)?
                } else {
                    0
                };
                let modified = if common & MODIFIED != 0 {
                    time(row, 52)?
                } else {
                    0
                };
                let child_path = path.join(name);
                #[cfg(target_os = "macos")]
                let (kind, icon) =
                    crate::tools::macos_alias::enrich_kind_and_icon(&child_path, kind, size);
                #[cfg(windows)]
                let (kind, icon) = crate::tools::windows_lnk::enrich_kind_and_icon(&child_path, kind, size);
                #[cfg(not(any(target_os = "macos", windows)))]
                let icon = String::new();
                entries.push(Entry(name.to_owned(), kind, size, created, modified, icon));
            }
        }
        Ok(entries)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn directory_attributes_match_individual_files() {
        let tmp = tempfile::tempdir().unwrap();
        fs::create_dir(tmp.path().join("folder")).unwrap();
        fs::write(tmp.path().join("文件.md"), "hello").unwrap();
        #[cfg(unix)]
        std::os::unix::fs::symlink("folder", tmp.path().join("alias")).unwrap();
        #[cfg(target_os = "macos")]
        let entries = bulk::list(tmp.path()).unwrap();
        #[cfg(not(target_os = "macos"))]
        let entries = list(tmp.path()).unwrap();
        for e in entries {
            let expected = entry(&tmp.path().join(&e.0)).unwrap();
            assert_eq!((e.1, e.3, e.4), (expected.1, expected.3, expected.4));
            if e.1 == 0 {
                assert_eq!(e.2, expected.2);
            }
        }
    }
}
