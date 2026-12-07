use objc2_foundation::{NSString, NSURL, NSURLBookmarkResolutionOptions};
use std::path::{Path, PathBuf};

/// Finder aliases are tiny; skip obvious regular files.
const MAX_ALIAS_BYTES: u64 = 256 * 1024;

/// Marks folder/file aliases (kinds 3 and 2) and returns the target basename for UI icons.
pub fn enrich_kind_and_icon(path: &Path, kind: u8, size: u64) -> (u8, String) {
    if kind != 0 || size > MAX_ALIAS_BYTES {
        return (kind, String::new());
    }
    let Some(target) = try_resolve_alias(path) else {
        return (kind, String::new());
    };
    let kind = if target.is_dir() { 3 } else { 2 };
    let icon = target
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("")
        .to_owned();
    (kind, icon)
}

pub fn resolve_for_navigation(path: &Path) -> PathBuf {
    try_resolve_alias(path).unwrap_or_else(|| path.to_path_buf())
}

fn try_resolve_alias(path: &Path) -> Option<PathBuf> {
    let text = path.to_str()?;
    let url = NSURL::fileURLWithPath(&NSString::from_str(text));
    let options = NSURLBookmarkResolutionOptions::WithoutUI
        | NSURLBookmarkResolutionOptions::WithoutMounting;
    let resolved = NSURL::URLByResolvingAliasFileAtURL_options_error(&url, options).ok()?;
    let s = resolved.path()?.to_string();
    if s.is_empty() {
        return None;
    }
    Some(PathBuf::from(s))
}