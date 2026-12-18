#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]
mod agent_tools;
mod platform;
mod watch;

use fenn_core::tools::{
    directory,
    index::FolderIndex,
    operations::{Mutation, Operations},
    preview, search, sharing,
    storage::Database,
    terminal::Terminal,
};
use fenn_core::Result as CoreResult;
use serde_json::{json, Value};
use std::sync::atomic::{AtomicU64, Ordering};
use std::{
    collections::HashMap,
    path::{Path, PathBuf},
    sync::Mutex,
};
use tauri::{
    ipc::{Channel, Response},
    AppHandle, Manager,
};

struct Explorer {
    database: Database,
    index: FolderIndex,
    operations: Mutex<Operations>,
    terminals: Mutex<HashMap<String, Terminal>>,
}
struct PreviewCache(tempfile::TempDir);
static CANCELLED_SHARE_SCAN: AtomicU64 = AtomicU64::new(0);

async fn blocking<T: Send + 'static>(
    work: impl FnOnce() -> CoreResult<T> + Send + 'static,
) -> Result<T, String> {
    tauri::async_runtime::spawn_blocking(move || work().map_err(|e| e.to_string()))
        .await
        .map_err(|e| e.to_string())?
}

#[tauri::command]
async fn list_folder(app: AppHandle, path: PathBuf) -> Result<Response, String> {
    blocking(move || {
        let rows = app.state::<Explorer>().index.list(&path)?;
        let bytes = serde_json::to_vec(rows.as_ref())?;
        Ok(Response::new(bytes))
    })
    .await
}
#[tauri::command]
async fn folder_delta(
    path: PathBuf,
    names: Vec<String>,
) -> Result<Vec<(String, Option<directory::Entry>)>, String> {
    blocking(move || {
        names
            .into_iter()
            .map(|name| {
                let entry = directory::named_entry(&path, &name)?;
                Ok((name, entry))
            })
            .collect()
    })
    .await
}
#[tauri::command]
async fn measure_selection(paths: Vec<PathBuf>, generation: u64) -> Result<Option<u64>, String> {
    static LATEST: AtomicU64 = AtomicU64::new(0);
    LATEST.fetch_max(generation, Ordering::Relaxed);
    blocking(move || {
        Ok(directory::selection_size(&paths, || {
            LATEST.load(Ordering::Relaxed) != generation
        })?)
    })
    .await
}

#[tauri::command]
async fn measure_folder_sizes(
    path: PathBuf,
    names: Vec<String>,
    generation: u64,
) -> Result<Vec<(String, Option<u64>)>, String> {
    static LATEST: AtomicU64 = AtomicU64::new(0);
    LATEST.fetch_max(generation, Ordering::Relaxed);
    if names.is_empty() {
        return Ok(Vec::new());
    }
    blocking(move || {
        let cancelled = || LATEST.load(Ordering::Relaxed) != generation;
        let mut sizes = Vec::with_capacity(names.len());
        for name in names {
            if cancelled() {
                break;
            }
            let size = directory::named_folder_size(&path, &name, cancelled)
                .ok()
                .flatten();
            sizes.push((name, size));
        }
        Ok(sizes)
    })
    .await
}

fn startup(app: &AppHandle) -> CoreResult<Value> {
    let home = app.path().home_dir()?;
    let quick = [
        ("Home", Some(home.clone())),
        ("Desktop", app.path().desktop_dir().ok()),
        ("Documents", app.path().document_dir().ok()),
        ("Downloads", app.path().download_dir().ok()),
        ("Music", app.path().audio_dir().ok()),
        ("Pictures", app.path().picture_dir().ok()),
        ("Movies", app.path().video_dir().ok()),
    ];
    let quick: Vec<_> = quick
        .into_iter()
        .filter_map(|(name, p)| {
            p.filter(|p| p.is_dir())
                .map(|p| json!({"name":name,"path":p}))
        })
        .collect();
    Ok(
        json!({"home":home,"quick":quick,"volumes":platform::volumes(),"platform":std::env::consts::OS}),
    )
}
fn path_arg(v: &Value) -> CoreResult<&Path> {
    Ok(Path::new(v["path"].as_str().ok_or("Missing path")?))
}
fn access_path(args: &Value) -> CoreResult<PathBuf> {
    Ok(directory::resolve_navigation_path(path_arg(args)?))
}
#[tauri::command]
async fn file_request(app: AppHandle, operation: String, args: Value) -> Result<Value, String> {
    blocking(move || {
        let state = app.state::<Explorer>();
        match operation.as_str() {
            "startup" => startup(&app),
            "volumes" => Ok(json!(platform::volumes())),
            "resolve" => {
                let path = directory::resolve_navigation_path(&search::resolve(
                    Path::new(args["cwd"].as_str().unwrap_or("")),
                    args["path"].as_str().ok_or("Missing path")?,
                ));
                let path = dunce::canonicalize(path)?;
                Ok(json!({"path":path,"directory":path.is_dir()}))
            }
            "stat" => Ok(json!(directory::entry(path_arg(&args)?)?)),
            "openNearbyDevicePicker" => {
                let paths: Vec<PathBuf> = serde_json::from_value(args["paths"].clone())?;
                platform::open_nearby_device_picker(&paths)?;
                Ok(Value::Null)
            }
            "prepareShare" => {
                let generation = args["generation"].as_u64().ok_or("Missing share scan ID")?;
                let result =
                    sharing::prepare(serde_json::from_value(args["paths"].clone())?, || {
                        CANCELLED_SHARE_SCAN.load(Ordering::Relaxed) >= generation
                    })?;
                Ok(json!(result))
            }
            "cancelShareScan" => {
                CANCELLED_SHARE_SCAN.fetch_max(
                    args["generation"].as_u64().ok_or("Missing share scan ID")?,
                    Ordering::Relaxed,
                );
                Ok(Value::Null)
            }
            "shareFiles" => {
                let manifest =
                    sharing::prepare(serde_json::from_value(args["paths"].clone())?, || false)?;
                Ok(json!(manifest.map(|share| share.files)))
            }
            "undoStatus" => Ok(json!(state.operations.lock().unwrap().latest_undo()?)),
            "undoBatch" => Ok(json!(state.operations.lock().unwrap().undo(
                Some(args["id"].as_i64().ok_or("Missing operation ID")?),
                "user"
            ))),
            "applyReviewedChanges" => {
                let changes = serde_json::from_value(args["changes"].clone())?;
                Ok(json!(state
                    .operations
                    .lock()
                    .unwrap()
                    .apply_changes(changes)))
            }
            "mutate" => {
                let request = serde_json::from_value::<Mutation>(args)?;
                Ok(json!(state
                    .operations
                    .lock()
                    .unwrap()
                    .run(&request, "user")))
            }
            "read" => search::read_file(&access_path(&args)?, &args),
            "zip" => preview::zip(&access_path(&args)?),
            "asset" => Ok(json!(platform::asset(&app, &access_path(&args)?)?)),
            "legacyWordPreview" => platform::legacy_word_preview(&app, &access_path(&args)?),
            "thumbnail" => platform::thumbnail(&app, &access_path(&args)?),
            "folderInfo" => {
                let path = access_path(&args)?;
                let (rows, unavailable) = match directory::list(&path) {
                    Ok(rows) => (rows, false),
                    Err(_) => (Vec::new(), true),
                };
                let count = rows.iter().filter(|r| r.is_dir()).count();
                let sample: Vec<_> = rows.iter().take(8).map(|e| &e.0).collect();
                Ok(json!({
                    "folders": count,
                    "files": rows.len() - count,
                    "sample": sample,
                    "unavailable": unavailable,
                }))
            }
            "preferences" => state.database.preferences(),
            "savePreferences" => {
                state
                    .database
                    .save_preferences(serde_json::from_value(args["patch"].clone())?)?;
                Ok(Value::Null)
            }
            "view" => Ok(json!(state.database.view(path_arg(&args)?)?)),
            "saveView" => {
                state.database.save_view(
                    path_arg(&args)?,
                    serde_json::from_value(args["view"].clone())?,
                )?;
                Ok(Value::Null)
            }
            "agent" => agent_tools::call(&app, &state, &args),
            op => platform::system(&app, op, path_arg(&args)?, args["appPath"].as_str()),
        }
    })
    .await
}
#[tauri::command]
async fn terminal_start(
    app: AppHandle,
    id: String,
    path: PathBuf,
    cols: u16,
    rows: u16,
    output: Channel<Value>,
) -> Result<(), String> {
    blocking(move || {
        if !path.is_dir() {
            return Err("Terminal directory does not exist".into());
        }
        let term = Terminal::start(&path, cols, rows, move |data| {
            output.send(json!(data)).is_ok()
        })?;
        app.state::<Explorer>()
            .terminals
            .lock()
            .unwrap()
            .insert(id, term);
        Ok(())
    })
    .await
}
#[tauri::command]
fn terminal_control(
    state: tauri::State<Explorer>,
    id: String,
    action: String,
    data: Option<String>,
    cols: Option<u16>,
    rows: Option<u16>,
) -> Result<(), String> {
    let mut terms = state.terminals.lock().unwrap();
    if action == "close" {
        terms.remove(&id);
        return Ok(());
    }
    let term = terms.get_mut(&id).ok_or("Terminal has closed")?;
    match action.as_str() {
        "write" => term.write(data.as_deref().unwrap_or("")),
        "resize" => term.resize(cols.unwrap_or(80), rows.unwrap_or(24)),
        _ => Err("Unknown terminal action".into()),
    }
}
fn main() {
    tauri::Builder::default()
        .plugin(tauri_plugin_single_instance::init(|app, _, _| {
            if let Some(window) = app.get_webview_window("main") {
                let _ = window.unminimize();
                let _ = window.show();
                let _ = window.set_focus();
            }
        }))
        .plugin(tauri_plugin_opener::init())
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_clipboard_manager::init())
        .manage(watch::Watches::default())
        .setup(|app| {
            let database = Database::new(app.path().app_data_dir()?);
            let index = FolderIndex::new(database.clone());
            app.manage(Explorer {
                operations: Mutex::new(Operations::new(database.clone(), index.clone())),
                database,
                index,
                terminals: Mutex::default(),
            });
            app.manage(PreviewCache(
                tempfile::Builder::new()
                    .prefix("fenn-previews-")
                    .tempdir()?,
            ));
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            list_folder,
            folder_delta,
            measure_selection,
            measure_folder_sizes,
            file_request,
            watch::watch_folder,
            watch::unwatch_folder,
            terminal_start,
            terminal_control
        ])
        .run(tauri::generate_context!())
        .expect("Start Fenn Files");
}
