use super::directory::KIND_SHORTCUT;
use lnk::encoding::WINDOWS_1252;
use lnk::ShellLink;
use std::path::{Path, PathBuf};

const MAX_LNK_BYTES: u64 = 256 * 1024;

pub fn enrich_kind_and_icon(path: &Path, kind: u8, size: u64) -> (u8, String) {
    if kind != 0 || size > MAX_LNK_BYTES || !is_shell_link_path(path) {
        return (kind, String::new());
    }
    let Some(target) = try_resolve_lnk(path) else {
        return (kind, String::new());
    };
    let kind = (if target.is_dir() { 3 } else { 2 }) | KIND_SHORTCUT;
    let icon = target
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("")
        .to_owned();
    (kind, icon)
}

pub fn resolve_for_navigation(path: &Path) -> PathBuf {
    try_resolve_lnk(path).unwrap_or_else(|| path.to_path_buf())
}

fn is_shell_link_path(path: &Path) -> bool {
    path.extension()
        .and_then(|ext| ext.to_str())
        .is_some_and(|ext| ext.eq_ignore_ascii_case("lnk"))
}

fn try_resolve_lnk(path: &Path) -> Option<PathBuf> {
    if !is_shell_link_path(path) {
        return None;
    }
    let link = ShellLink::open(path, WINDOWS_1252).ok()?;
    let parent = path.parent().unwrap_or(Path::new("."));
    if let Some(target) = link.link_target() {
        return Some(normalize_lnk_target(parent, &target));
    }
    let relative = link
        .string_data()
        .relative_path()
        .as_ref()
        .filter(|s| !s.is_empty())
        .map(|s| normalize_lnk_target(parent, s))?;
    Some(relative)
}

fn normalize_lnk_target(lnk_parent: &Path, target: &str) -> PathBuf {
    let trimmed = target.trim();
    if trimmed.is_empty() {
        return PathBuf::from(trimmed);
    }
    let path = PathBuf::from(trimmed);
    if is_windows_absolute(trimmed) {
        path
    } else {
        lnk_parent.join(path)
    }
}

fn is_windows_absolute(target: &str) -> bool {
    let bytes = target.as_bytes();
    if target.starts_with("\\\\") {
        return true;
    }
    bytes.len() >= 3
        && bytes[1] == b':'
        && (bytes[2] == b'\\' || bytes[2] == b'/')
        && bytes[0].is_ascii_alphabetic()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn absolute_detection() {
        assert!(is_windows_absolute(r"C:\foo"));
        assert!(is_windows_absolute(r"\\server\share"));
        assert!(!is_windows_absolute("relative\\dir"));
    }

    #[test]
    fn relative_target_joins_parent() {
        let parent = Path::new(r"C:\Users\me\Desktop");
        let got = normalize_lnk_target(parent, r"..\Documents");
        assert_eq!(got, parent.join(r"..\Documents"));
    }
}