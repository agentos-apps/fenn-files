use fenn_core::tools::index::{watch_descendants, Callback, DescendantWatch, Subscription};
use serde::Serialize;
use std::{
    collections::HashMap,
    path::PathBuf,
    sync::{Arc, Mutex},
};
use tauri::{ipc::Channel, Manager};

#[derive(Default)]
pub struct Watches(Mutex<HashMap<String, Watch>>);
enum Watch {
    Folder { _subscription: Subscription },
    Descendants { _subscription: DescendantWatch },
}
#[derive(Serialize)]
pub struct Change {
    names: Vec<String>,
    rescan: bool,
}
#[tauri::command]
pub async fn watch_folder(
    app: tauri::AppHandle,
    id: String,
    path: PathBuf,
    events: Channel<Change>,
    recursive: Option<bool>,
) -> Result<(), String> {
    super::blocking(move || {
        let listener: Callback = Arc::new(move |names, rescan| {
            let _ = events.send(Change {
                names: names.to_vec(),
                rescan,
            });
        });
        let watch = if recursive.unwrap_or_default() {
            Watch::Descendants {
                _subscription: watch_descendants(&path, listener)?,
            }
        } else {
            Watch::Folder {
                _subscription: app
                    .state::<super::Explorer>()
                    .index
                    .subscribe(&path, listener)?,
            }
        };
        app.state::<Watches>().0.lock().unwrap().insert(id, watch);
        Ok(())
    })
    .await
}
#[tauri::command]
pub async fn unwatch_folder(app: tauri::AppHandle, id: String) -> Result<(), String> {
    super::blocking(move || {
        app.state::<Watches>().0.lock().unwrap().remove(&id);
        Ok(())
    })
    .await
}
