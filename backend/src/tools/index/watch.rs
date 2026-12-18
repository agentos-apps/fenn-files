use super::{rows, Event, FolderIndex};
use crate::Result;
use notify::{event::ModifyKind, Config, EventKind, RecommendedWatcher, RecursiveMode, Watcher};
use std::{
    collections::HashMap,
    path::{Path, PathBuf},
    sync::{
        atomic::{AtomicBool, Ordering},
        mpsc::Sender,
        Arc, Mutex, Weak,
    },
};

pub type Callback = Arc<dyn Fn(&[String], bool) + Send + Sync>;
pub struct DescendantWatch {
    _watcher: RecommendedWatcher,
}

/// Report the immediate children whose subtree may have changed without touching the index.
pub fn watch_descendants(folder: &Path, listener: Callback) -> Result<DescendantWatch> {
    let folder = std::fs::canonicalize(folder)?;
    let root = folder.clone();
    let mut watcher = RecommendedWatcher::new(
        move |event: notify::Result<notify::Event>| match event {
            Ok(event) if !matches!(event.kind, EventKind::Access(_)) => {
                let rescan = event.need_rescan() || event.paths.is_empty();
                let names: Vec<_> = event
                    .paths
                    .iter()
                    .filter_map(|path| path.strip_prefix(&root).ok()?.components().next())
                    .filter_map(|part| part.as_os_str().to_str().map(str::to_owned))
                    .collect();
                if rescan || !names.is_empty() {
                    listener(&names, rescan);
                }
            }
            Err(_) => listener(&[], true),
            _ => {}
        },
        Config::default().with_follow_symlinks(false),
    )?;
    watcher.watch(&folder, RecursiveMode::Recursive)?;
    Ok(DescendantWatch { _watcher: watcher })
}

type Listeners = Arc<Mutex<HashMap<u64, Callback>>>;
pub(super) type Observers = HashMap<PathBuf, Observer>;
const IDLE_LIMIT: usize = 12;

pub(super) struct Observer {
    watcher: RecommendedWatcher,
    alive: Arc<AtomicBool>,
    listeners: Listeners,
    id: u64,
    last_used: u64,
    folder: PathBuf,
    tx: Sender<Event>,
}
impl Drop for Observer {
    fn drop(&mut self) {
        let _ = self.tx.send(Event::Stop(self.folder.clone(), self.id));
    }
}
pub struct Subscription {
    id: u64,
    listeners: Listeners,
    observers: Weak<Mutex<Observers>>,
}
impl Drop for Subscription {
    fn drop(&mut self) {
        self.listeners.lock().unwrap().remove(&self.id);
        if let Some(map) = self.observers.upgrade() {
            prune(&mut map.lock().unwrap());
        }
    }
}
fn prune(map: &mut Observers) {
    if map.len() <= IDLE_LIMIT {
        return;
    }
    let mut idle: Vec<_> = map
        .iter()
        .filter(|(_, obs)| obs.listeners.lock().unwrap().is_empty())
        .map(|(path, obs)| (obs.last_used, path.clone()))
        .collect();
    if idle.len() > IDLE_LIMIT {
        idle.sort_unstable_by_key(|(used, _)| *used);
        for (_, path) in idle.iter().take(idle.len() - IDLE_LIMIT) {
            map.remove(path);
        }
    }
}
impl FolderIndex {
    pub fn subscribe(&self, folder: &Path, listener: Callback) -> Result<Subscription> {
        let path = dunce::canonicalize(folder)?;
        self.observe(&path, Some(listener))?
            .ok_or_else(|| "Missing directory subscription".into())
    }
    pub(super) fn observe(
        &self,
        folder: &Path,
        listener: Option<Callback>,
    ) -> Result<Option<Subscription>> {
        let mut map = self.observers.lock().unwrap();
        let id = self.next_id();
        if !map
            .get(folder)
            .is_some_and(|o| o.alive.load(Ordering::Acquire))
        {
            let listeners = map
                .get(folder)
                .map(|o| o.listeners.clone())
                .unwrap_or_default();
            let observer = self.open_watch(folder, listeners, id)?;
            map.insert(folder.to_owned(), observer);
        }
        let obs = map.get_mut(folder).expect("opened directory observer");
        obs.last_used = id;
        let subscription = listener.map(|cb| {
            obs.listeners.lock().unwrap().insert(id, cb);
            Subscription {
                id,
                listeners: obs.listeners.clone(),
                observers: Arc::downgrade(&self.observers),
            }
        });
        prune(&mut map);
        Ok(subscription)
    }
    fn open_watch(&self, folder: &Path, listeners: Listeners, id: u64) -> Result<Observer> {
        let native = std::fs::canonicalize(folder)?;
        let root = native.clone();
        let key = folder.to_owned();
        let tx = self.tx.clone();
        let db = self.db.clone();
        let sinks = listeners.clone();
        let alive = Arc::new(AtomicBool::new(true));
        let valid = alive.clone();
        let watcher = notify::recommended_watcher(move |event: notify::Result<notify::Event>| {
            let mut names = Vec::new();
            let mut rescan = true;
            match event {
                Ok(event) => {
                    if matches!(event.kind, EventKind::Access(_)) {
                        return;
                    }
                    rescan = event.need_rescan() || event.paths.is_empty();
                    for path in event.paths {
                        if path == root
                            && matches!(
                                event.kind,
                                EventKind::Remove(_) | EventKind::Modify(ModifyKind::Name(_))
                            )
                        {
                            valid.store(false, Ordering::Release);
                            rescan = true;
                        } else if path.parent() == Some(root.as_path()) {
                            if let Some(name) = path.file_name().and_then(|n| n.to_str()) {
                                if !rows::ignored(&db, &key, name) {
                                    names.push(name.to_owned());
                                }
                            }
                        }
                    }
                }
                Err(_) => {
                    valid.store(false, Ordering::Release);
                }
            }
            if rescan || !names.is_empty() {
                let _ = tx.send(Event::Changed {
                    folder: key.clone(),
                    id,
                    names: names.clone(),
                    rescan,
                });
                let callbacks: Vec<_> = sinks.lock().unwrap().values().cloned().collect();
                for callback in callbacks {
                    callback(&names, rescan);
                }
            }
        })?;
        self.tx.send(Event::Start(folder.to_owned(), id))?;
        let mut observer = Observer {
            watcher,
            alive,
            listeners,
            id,
            last_used: id,
            folder: folder.to_owned(),
            tx: self.tx.clone(),
        };
        observer
            .watcher
            .watch(&native, RecursiveMode::NonRecursive)?;
        Ok(observer)
    }
}
