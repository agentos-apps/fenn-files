use super::directory::KIND_ALIAS;
use objc2::rc::Retained;
use objc2_foundation::{NSNumber, NSString, NSURL, NSURLBookmarkResolutionOptions, NSURLIsAliasFileKey};
use std::path::{Path, PathBuf};

const MAX_ALIAS_BYTES: u64 = 256 * 1024;

pub fn enrich_kind_and_icon(path: &Path, kind: u8, size: u64) -> (u8, String) {
    if kind != 0 || size > MAX_ALIAS_BYTES || !is_finder_alias(path) {
        return (kind, String::new());
    }
    let Some(target) = try_resolve_alias(path) else {
        return (kind, String::new());
    };
    let kind = (if target.is_dir() { 3 } else { 2 }) | KIND_ALIAS;
    let icon = target
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("")
        .to_owned();
    (kind, icon)
}

pub fn resolve_for_navigation(path: &Path) -> PathBuf {
    if is_finder_alias(path) {
        return try_resolve_alias(path).unwrap_or_else(|| path.to_path_buf());
    }
    path.to_path_buf()
}

fn is_finder_alias(path: &Path) -> bool {
    let text = match path.to_str() {
        Some(value) => value,
        None => return false,
    };
    let url = NSURL::fileURLWithPath(&NSString::from_str(text));
    let mut value = None;
    if unsafe { url.getResourceValue_forKey_error(&mut value, NSURLIsAliasFileKey) }.is_err() {
        return false;
    }
    let Some(object) = value else {
        return false;
    };
    let number: Retained<NSNumber> = unsafe { Retained::cast(object) };
    number.boolValue()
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