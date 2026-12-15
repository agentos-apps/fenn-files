use base64::prelude::{Engine as _, BASE64_STANDARD};
use fenn_core::tools::directory;
use fenn_core::Result;
use serde_json::{json, Value};
use std::{
    path::{Path, PathBuf},
    process::Command,
};
#[cfg(target_os = "macos")]
use std::{
    process::Stdio,
    thread,
    time::{Duration, Instant},
};
use tauri::{AppHandle, Manager, Url};
use tauri_plugin_opener::OpenerExt;

struct VolumeEntry {
    path: PathBuf,
    ejectable: bool,
}

fn volume_paths() -> Vec<PathBuf> {
    #[cfg(target_os = "macos")]
    return std::fs::read_dir("/Volumes")
        .into_iter()
        .flatten()
        .flatten()
        .map(|e| e.path())
        .filter(|p| p.is_dir() && std::fs::canonicalize(p).ok().as_deref() != Some(Path::new("/")))
        .filter(|p| volume_is_browsable(p))
        .collect();
    #[cfg(windows)]
    return (b'A'..=b'Z')
        .map(|c| PathBuf::from(format!("{}:\\", c as char)))
        .filter(|p| p.exists())
        .collect();
    #[cfg(target_os = "linux")]
    return ["/media", "/run/media"]
        .iter()
        .flat_map(|dir| {
            std::fs::read_dir(Path::new(dir).join(std::env::var("USER").unwrap_or_default()))
                .into_iter()
                .flatten()
                .flatten()
                .map(|e| e.path())
        })
        .collect();
}

fn volume_is_ejectable(path: &Path) -> bool {
    #[cfg(windows)]
    {
        use windows_sys::Win32::Storage::FileSystem::GetDriveTypeW;
        use windows_sys::Win32::System::WindowsProgramming::{
            DRIVE_CDROM, DRIVE_RAMDISK, DRIVE_REMOVABLE,
        };
        let Some(text) = path.to_str() else {
            return false;
        };
        let mut chars = text.chars();
        let Some(letter) = chars.next() else {
            return false;
        };
        if chars.next() != Some(':') {
            return false;
        }
        let root = format!("{}:\\", letter.to_uppercase());
        let wide: Vec<u16> = root.encode_utf16().chain(std::iter::once(0)).collect();
        let kind = unsafe { GetDriveTypeW(wide.as_ptr()) };
        return kind == DRIVE_REMOVABLE || kind == DRIVE_CDROM || kind == DRIVE_RAMDISK;
    }
    #[cfg(not(windows))]
    {
        let _ = path;
        true
    }
}

pub fn volumes() -> Vec<Value> {
    volume_paths()
        .into_iter()
        .map(|path| {
            let ejectable = volume_is_ejectable(&path);
            json!({ "path": path.display().to_string(), "ejectable": ejectable })
        })
        .collect()
}

fn find_volume(path: &Path) -> Option<VolumeEntry> {
    let target = normalize_volume_path(path).unwrap_or_else(|| path.to_path_buf());
    volume_paths()
        .into_iter()
        .find(|candidate| {
            normalize_volume_path(candidate).as_ref() == Some(&target)
                || candidate == &target
                || candidate == path
        })
        .map(|candidate| VolumeEntry {
            path: candidate.clone(),
            ejectable: volume_is_ejectable(&candidate),
        })
}

fn normalize_volume_path(path: &Path) -> Option<PathBuf> {
    #[cfg(windows)]
    {
        let text = path.to_str()?;
        let mut chars = text.chars();
        let letter = chars.next()?;
        if chars.next()? != ':' {
            return None;
        }
        return Some(PathBuf::from(format!("{}:\\", letter.to_uppercase())));
    }
    #[cfg(not(windows))]
    {
        std::fs::canonicalize(path).ok()
    }
}

#[cfg(windows)]
fn eject_windows_drive(path: &Path) -> Result<()> {
    let text = path.to_str().ok_or("Invalid drive path")?;
    let letter = text.chars().next().ok_or("Invalid drive path")?;
    let script = format!(
        "$item = (New-Object -ComObject Shell.Application).Namespace(17).ParseName('{letter}:');
if ($null -eq $item) {{ throw 'Drive not found' }}
$item.InvokeVerb('Eject')"
    );
    run(Command::new("powershell").args([
        "-NoProfile",
        "-NonInteractive",
        "-Command",
        &script,
    ]))
}

#[cfg(target_os = "macos")]
fn volume_is_browsable(path: &Path) -> bool {
    use std::{ffi::CString, os::unix::ffi::OsStrExt};

    unsafe extern "C" {
        fn fenn_volume_is_browsable(path: *const std::ffi::c_char) -> bool;
    }

    CString::new(path.as_os_str().as_bytes())
        .is_ok_and(|path| unsafe { fenn_volume_is_browsable(path.as_ptr()) })
}

pub fn apps(path: &Path) -> Result<Value> {
    #[cfg(target_os = "macos")]
    {
        use std::ffi::{c_char, CStr, CString};
        unsafe extern "C" {
            fn fenn_applications(path: *const c_char) -> *mut c_char;
            fn free(ptr: *mut std::ffi::c_void);
        }
        let p = CString::new(path.to_str().ok_or("Invalid path")?)?;
        let ptr = unsafe { fenn_applications(p.as_ptr()) };
        if ptr.is_null() {
            return Ok(json!([]));
        }
        let result = serde_json::from_slice(unsafe { CStr::from_ptr(ptr) }.to_bytes());
        unsafe { free(ptr.cast()) };
        Ok(result?)
    }
    #[cfg(not(target_os = "macos"))]
    {
        let _ = path;
        Ok(json!([]))
    }
}
fn run(cmd: &mut Command) -> Result<()> {
    let output = cmd.output()?;
    if !output.status.success() {
        return Err(String::from_utf8_lossy(&output.stderr).into_owned().into());
    }
    Ok(())
}

fn nearby_send_url(paths: &[PathBuf]) -> Result<Url> {
    if paths.is_empty() || paths.iter().any(|path| !path.is_absolute()) {
        return Err("Choose a file or folder to send".into());
    }
    // The AgentOS system menu passes original paths as a base64-encoded UTF-8 JSON array.
    let files = BASE64_STANDARD.encode(serde_json::to_vec(paths)?);
    Ok(Url::parse_with_params(
        "agentos://nearby-send",
        [("files", files)],
    )?)
}

pub fn open_nearby_device_picker(paths: &[PathBuf]) -> Result<()> {
    let url = nearby_send_url(paths)?;
    #[cfg(target_os = "macos")]
    {
        use std::ffi::{c_char, CString};
        unsafe extern "C" {
            fn fenn_open_nearby_device_picker(url: *const c_char) -> bool;
        }
        let url = CString::new(url.as_str())?;
        if !unsafe { fenn_open_nearby_device_picker(url.as_ptr()) } {
            return Err("AgentOS Desktop could not open the device picker".into());
        }
    }
    #[cfg(not(target_os = "macos"))]
    tauri_plugin_opener::open_url(url.as_str(), None::<&str>)?;
    Ok(())
}

pub fn terminal_app() -> &'static str {
    if cfg!(target_os = "macos") {
        "/System/Applications/Utilities/Terminal.app"
    } else if cfg!(windows) {
        "wt.exe"
    } else {
        "x-terminal-emulator"
    }
}

pub fn system(app: &AppHandle, op: &str, path: &Path, application: Option<&str>) -> Result<Value> {
    let open_target = directory::resolve_navigation_path(path);
    let text = path.to_str().ok_or("Invalid path")?;
    let open_text = open_target
        .to_str()
        .ok_or("Invalid path")?;
    match op {
        "list_open_with_apps" => return apps(&open_target),
        "open_file" => {
            app.opener().open_path(open_text, None::<&str>)?;
        }
        #[cfg(windows)]
        "choose_application" => {
            Command::new("rundll32.exe")
                .arg("shell32.dll,OpenAs_RunDLL")
                .arg(path)
                .spawn()?;
        }
        "open_with" => {
            let program = application.ok_or("Choose an application")?;
            #[cfg(target_os = "macos")]
            run(Command::new("/usr/bin/open").args(["-a", program, open_text]))?;
            #[cfg(not(target_os = "macos"))]
            {
                Command::new(program).arg(&open_target).spawn()?;
            }
        }
        "reveal" => {
            app.opener().reveal_item_in_dir(path)?;
        }
        "open_in_terminal" => {
            #[cfg(target_os = "macos")]
            run(Command::new("/usr/bin/open").args([
                "-a",
                application.unwrap_or(terminal_app()),
                text,
            ]))?;
            #[cfg(windows)]
            {
                Command::new(application.unwrap_or(terminal_app()))
                    .arg("-d")
                    .arg(text)
                    .spawn()?;
            }
            #[cfg(target_os = "linux")]
            {
                Command::new(application.unwrap_or(terminal_app()))
                    .current_dir(path)
                    .spawn()?;
            }
        }
        "eject" => {
            let volume = find_volume(path).ok_or("Select a mounted volume")?;
            if !volume.ejectable {
                return Err("This drive cannot be ejected".into());
            }
            #[cfg(target_os = "macos")]
            if run(Command::new("/usr/sbin/diskutil").arg("eject").arg(&volume.path)).is_err() {
                run(Command::new("/usr/sbin/diskutil").arg("unmount").arg(&volume.path))?;
            }
            #[cfg(target_os = "linux")]
            run(Command::new("gio").arg("mount").arg("-u").arg(&volume.path))?;
            #[cfg(windows)]
            eject_windows_drive(&volume.path)?;
        }
        _ => return Err("Unknown system operation".into()),
    }
    Ok(json!({"success":true,"path":path}))
}
pub fn asset(app: &AppHandle, path: &Path) -> Result<PathBuf> {
    let p = std::fs::canonicalize(path)?;
    if !p.is_file() {
        return Err("Expected a file".into());
    }
    app.asset_protocol_scope().allow_file(&p)?;
    Ok(p)
}
pub fn thumbnail(app: &AppHandle, path: &Path) -> Result<Value> {
    #[cfg(target_os = "macos")]
    {
        let temporary = app.state::<crate::PreviewCache>();
        let cached = temporary.0.path().join(preview_cache_name(path, "png")?);
        if cached.is_file() {
            return Ok(json!(asset(app, &cached)?));
        }
        let dir = tempfile::tempdir_in(temporary.0.path())?;
        let mut command = Command::new("/usr/bin/qlmanage");
        command
            .args(["-t", "-s", "1000", "-o"])
            .arg(dir.path())
            .arg(path);
        if run_preview_command(&mut command, Duration::from_secs(5))? {
            if let Some(preview) = std::fs::read_dir(dir.path())?
                .flatten()
                .map(|e| e.path())
                .find(|p| p.extension().is_some_and(|x| x == "png"))
            {
                std::fs::rename(preview, &cached)?;
                return Ok(json!(asset(app, &cached)?));
            }
        }
    }
    let _ = (app, path);
    Ok(Value::Null)
}

pub fn legacy_word_preview(app: &AppHandle, path: &Path) -> Result<Value> {
    #[cfg(target_os = "macos")]
    if path
        .extension()
        .is_some_and(|extension| extension.eq_ignore_ascii_case("doc"))
    {
        let source = std::fs::canonicalize(path)?;
        if !source.is_file() {
            return Ok(Value::Null);
        }
        let temporary = app.state::<crate::PreviewCache>();
        let cached = temporary
            .0
            .path()
            .join(preview_cache_name(&source, "docx")?);
        if !cached.is_file() {
            let dir = tempfile::tempdir_in(temporary.0.path())?;
            let output = dir.path().join("preview.docx");
            let mut command = Command::new("/usr/bin/textutil");
            command
                .args(["-convert", "docx", "-noload", "-nostore", "-output"])
                .arg(&output)
                .arg(&source);
            if !run_preview_command(&mut command, Duration::from_secs(5))? || !output.is_file() {
                return Ok(Value::Null);
            }
            std::fs::rename(output, &cached)?;
        }
        return Ok(json!(asset(app, &cached)?));
    }
    let _ = (app, path);
    Ok(Value::Null)
}

#[cfg(target_os = "macos")]
fn preview_cache_name(path: &Path, extension: &str) -> std::io::Result<String> {
    use std::hash::{Hash, Hasher};
    let mut key = std::collections::hash_map::DefaultHasher::new();
    let meta = std::fs::metadata(path)?;
    path.hash(&mut key);
    meta.len().hash(&mut key);
    meta.modified().ok().hash(&mut key);
    Ok(format!("{:x}.{extension}", key.finish()))
}

#[cfg(target_os = "macos")]
fn run_preview_command(command: &mut Command, timeout: Duration) -> std::io::Result<bool> {
    let mut child = command
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()?;
    let deadline = Instant::now() + timeout;
    loop {
        match child.try_wait() {
            Ok(Some(status)) => return Ok(status.success()),
            Ok(None) if Instant::now() < deadline => thread::sleep(Duration::from_millis(25)),
            result => {
                let _ = child.kill();
                let _ = child.wait();
                return result.map(|_| false);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[cfg(target_os = "macos")]
    #[test]
    fn preview_process_times_out() {
        let mut command = Command::new("/bin/sleep");
        command.arg("2");
        assert!(!run_preview_command(&mut command, Duration::from_millis(50)).unwrap());
    }

    #[test]
    fn agentos_picker_preserves_the_original_paths_in_its_files_parameter() {
        let base = std::env::temp_dir();
        let paths = vec![base.join("模型列表"), base.join("预算 + 100% & #✓ 😀.txt")];
        let url = nearby_send_url(&paths).unwrap();
        assert_eq!(url.scheme(), "agentos");
        assert_eq!(url.host_str(), Some("nearby-send"));
        let query: Vec<_> = url.query_pairs().collect();
        assert_eq!(query.len(), 1);
        assert_eq!(query[0].0, "files");
        let decoded = BASE64_STANDARD.decode(query[0].1.as_bytes()).unwrap();
        assert_eq!(
            serde_json::from_slice::<Vec<PathBuf>>(&decoded).unwrap(),
            paths
        );
        assert!(nearby_send_url(&[]).is_err());
        assert!(nearby_send_url(&[PathBuf::from("relative")]).is_err());
    }
}
