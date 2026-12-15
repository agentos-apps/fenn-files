use super::directory::KIND_SHORTCUT;
use encoding_rs::Encoding;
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
    let link = ShellLink::open(path, lnk_ansi_encoding()).ok()?;
    let parent = path.parent().unwrap_or(Path::new("."));
    if let Some(raw) = link
        .string_data()
        .relative_path()
        .as_ref()
        .filter(|s| !s.is_empty())
    {
        return Some(normalize_lnk_target(parent, raw));
    }
    if let Some(raw) = link_target_from_info(&link) {
        return Some(normalize_lnk_target(parent, &raw));
    }
    link.link_target()
        .map(|raw| normalize_lnk_target(parent, &raw))
}

/// ANSI fields in `.lnk` use the system default code page when not Unicode-encoded.
#[cfg(windows)]
fn lnk_ansi_encoding() -> &'static Encoding {
    use windows_sys::Win32::Globalization::GetACP;
    let acp = unsafe { GetACP() };
    acp_encoding(acp)
}

#[cfg(not(windows))]
fn lnk_ansi_encoding() -> &'static Encoding {
    encoding_rs::WINDOWS_1252
}

fn acp_encoding(acp: u32) -> &'static Encoding {
    match acp {
        936 => encoding_rs::GBK,
        950 => encoding_rs::BIG5,
        932 => encoding_rs::SHIFT_JIS,
        949 => encoding_rs::EUC_KR,
        874 => encoding_rs::WINDOWS_874,
        1250 => encoding_rs::WINDOWS_1250,
        1251 => encoding_rs::WINDOWS_1251,
        1252 => encoding_rs::WINDOWS_1252,
        1253 => encoding_rs::WINDOWS_1253,
        1254 => encoding_rs::WINDOWS_1254,
        1255 => encoding_rs::WINDOWS_1255,
        1256 => encoding_rs::WINDOWS_1256,
        1257 => encoding_rs::WINDOWS_1257,
        1258 => encoding_rs::WINDOWS_1258,
        _ => encoding_rs::WINDOWS_1252,
    }
}

fn link_target_from_info(link: &ShellLink) -> Option<String> {
    let info = link.link_info().as_ref()?;
    if info
        .link_info_flags()
        .has_common_network_relative_link_and_path_suffix()
    {
        return link.link_target();
    }
    let base = info
        .local_base_path_unicode()
        .as_deref()
        .or_else(|| info.local_base_path())?;
    let suffix = info
        .common_path_suffix_unicode()
        .as_deref()
        .filter(|s| !s.is_empty())
        .or_else(|| {
            let ansi = info.common_path_suffix();
            (!ansi.is_empty()).then_some(ansi)
        })
        .unwrap_or("");
    Some(join_win_path(base, suffix))
}

fn join_win_path(base: &str, suffix: &str) -> String {
    let mut path = base.trim_end_matches(['\\', '/']).to_string();
    let suffix = suffix.trim_start_matches(['\\', '/']);
    if suffix.is_empty() {
        return path;
    }
    if !path.ends_with('\\') {
        path.push('\\');
    }
    path.push_str(suffix);
    path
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

    #[test]
    fn join_win_path_merges_suffix_once() {
        assert_eq!(
            join_win_path(r"C:\Users\me\Music", "随便起一个名字"),
            r"C:\Users\me\Music\随便起一个名字"
        );
        assert_eq!(
            join_win_path(r"C:\Users\me\Music\", "\\folder"),
            r"C:\Users\me\Music\folder"
        );
    }

    #[test]
    fn acp_936_uses_gbk() {
        assert!(std::ptr::eq(acp_encoding(936), encoding_rs::GBK));
    }
}