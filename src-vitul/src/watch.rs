use fenn_core::tools::index::Subscription;
use serde::Serialize;
use std::{
    collections::HashMap,
    path::PathBuf,
    sync::{Arc, Mutex},
};
use tauri::{ipc::Channel, Manager};

#[derive(Default)]
pub struct Watches(Mutex<HashMap<String, Subscription>>);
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
) -> Result<(), String> {
    super::blocking(move || {
        let subscription = app.state::<super::Explorer>().index.subscribe(
            &path,
            Arc::new(move |names, rescan| {
                let _ = events.send(Change {
                    names: names.to_vec(),
                    rescan,
                });
            }),
        )?;
        app.state::<Watches>()
            .0
            .lock()
            .unwrap()
            .insert(id, subscription);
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
