mod rows;
#[cfg(test)]
mod tests;
mod watch;

use super::{
    directory::{self, Entry},
    storage::Database,
};
use crate::Result;
use serde_json::Value;
use std::{
    collections::{HashMap, HashSet},
    fs,
    path::{Path, PathBuf},
    sync::{
        atomic::{AtomicU64, Ordering},
        mpsc::{self, Sender},
        Arc, Mutex,
    },
    time::SystemTime,
};
pub use watch::{watch_descendants, Callback, DescendantWatch, Subscription};

#[derive(Clone)]
pub struct FolderIndex {
    db: Database,
    tx: Sender<Event>,
    sequence: Arc<AtomicU64>,
    observers: Arc<Mutex<watch::Observers>>,
}
enum Event {
    Start(PathBuf, u64),
    Stop(PathBuf, u64),
    Begin(PathBuf, u64),
    Snapshot {
        folder: PathBuf,
        id: u64,
        rows: Arc<Vec<Entry>>,
        stamp: Stamp,
    },
    Failed(PathBuf, u64),
    Changed {
        folder: PathBuf,
        id: u64,
        names: Vec<String>,
        rescan: bool,
    },
    Mutated(Vec<PathBuf>),
    Query {
        folder: PathBuf,
        args: Value,
        observing: bool,
        reply: Sender<Result<Value>>,
    },
}

#[derive(PartialEq)]
struct Stamp {
    modified: SystemTime,
    #[cfg(unix)]
    identity: (u64, u64),
}
impl Stamp {
    fn read(path: &Path) -> std::io::Result<Self> {
        let meta = fs::metadata(path)?;
        Ok(Self {
            modified: meta.modified()?,
            #[cfg(unix)]
            identity: {
                use std::os::unix::fs::MetadataExt;
                (meta.dev(), meta.ino())
            },
        })
    }
}
fn is_legacy_folder(path: &Path) -> bool {
    path.components().any(|part| part.as_os_str() == ".fenn")
}

impl FolderIndex {
    pub fn new(db: Database) -> Self {
        let (tx, rx) = mpsc::channel();
        let mut worker = Worker {
            db: db.clone(),
            folders: HashMap::new(),
            pending: HashMap::new(),
        };
        std::thread::spawn(move || {
            for first in &rx {
                for event in std::iter::once(first).chain(rx.try_iter()) {
                    worker.handle(event);
                }
                for folder in worker.pending.keys().cloned().collect::<Vec<_>>() {
                    if let Err(e) = worker.flush(&folder) {
                        eprintln!("Fenn directory index: {e}");
                    }
                }
            }
        });
        Self {
            db,
            tx,
            sequence: Arc::new(AtomicU64::new(1)),
            observers: Default::default(),
        }
    }
    fn next_id(&self) -> u64 {
        self.sequence.fetch_add(1, Ordering::Relaxed)
    }

    /// The native list response never waits for SQLite. The worker reuses this exact enumeration.
    pub fn list(&self, path: &Path) -> Result<Arc<Vec<Entry>>> {
        let folder = dunce::canonicalize(path)?;
        if is_legacy_folder(&folder) {
            return Ok(Arc::new(directory::list(&folder)?));
        }
        let _ = self.observe(&folder, None);
        let stamp = Stamp::read(&folder)?;
        let id = self.next_id();
        self.tx.send(Event::Begin(folder.clone(), id))?;
        match directory::list(&folder) {
            Ok(list) => {
                let rows = Arc::new(list);
                self.tx.send(Event::Snapshot {
                    folder,
                    id,
                    rows: rows.clone(),
                    stamp,
                })?;
                Ok(rows)
            }
            Err(e) => {
                let _ = self.tx.send(Event::Failed(folder, id));
                Err(e.into())
            }
        }
    }
    pub fn query(&self, path: &Path, args: Value) -> Result<Value> {
        let folder = dunce::canonicalize(path)?;
        if is_legacy_folder(&folder) {
            return Err("Private Fenn metadata".into());
        }
        // Volumes without native notifications reconcile from disk at query time.
        let observing = self.observe(&folder, None).is_ok();
        let (reply, rx) = mpsc::channel();
        self.tx.send(Event::Query {
            folder,
            args,
            observing,
            reply,
        })?;
        rx.recv()?
    }
    pub fn mutated(&self, paths: Vec<PathBuf>) {
        if !paths.is_empty() {
            let _ = self.tx.send(Event::Mutated(paths));
        }
    }
}

#[derive(Default)]
struct Folder {
    watcher: Option<u64>,
    baseline: Option<Stamp>,
    capture: Option<Capture>,
}
struct Capture {
    id: u64,
    touched: HashSet<String>,
}
struct Worker {
    db: Database,
    folders: HashMap<PathBuf, Folder>,
    pending: HashMap<PathBuf, HashSet<String>>,
}
impl Worker {
    fn handle(&mut self, event: Event) {
        match event {
            Event::Start(folder, id) => {
                self.folders.insert(
                    folder,
                    Folder {
                        watcher: Some(id),
                        ..Default::default()
                    },
                );
            }
            Event::Stop(folder, id) => {
                if self.folders.get(&folder).and_then(|s| s.watcher) == Some(id) {
                    self.folders.remove(&folder);
                }
            }
            Event::Begin(folder, id) => {
                self.folders.entry(folder).or_default().capture = Some(Capture {
                    id,
                    touched: HashSet::new(),
                });
            }
            Event::Failed(folder, id) => {
                if self.take_capture(&folder, id).is_some() {
                    self.invalidate(&folder);
                }
            }
            Event::Snapshot {
                folder,
                id,
                rows,
                stamp,
            } => {
                if let Some(capture) = self.take_capture(&folder, id) {
                    let result = self.snapshot(&folder, &rows, capture.touched, stamp);
                    if let Err(e) = result {
                        self.invalidate(&folder);
                        eprintln!("Fenn directory index: {e}");
                    }
                }
            }
            Event::Changed {
                folder,
                id,
                names,
                rescan,
            } => {
                if self.folders.get(&folder).and_then(|s| s.watcher) != Some(id) {
                    return;
                }
                if rescan {
                    self.invalidate(&folder);
                } else {
                    self.dirty(&folder, names);
                }
            }
            Event::Mutated(paths) => self.mutated(paths),
            Event::Query {
                folder,
                args,
                observing,
                reply,
            } => {
                if !observing {
                    self.invalidate(&folder);
                }
                let _ = reply.send(self.query(&folder, &args));
            }
        }
    }
    fn mutated(&mut self, paths: Vec<PathBuf>) {
        let mut parents = HashMap::<PathBuf, HashSet<String>>::new();
        for path in paths {
            if let (Some(parent), Some(name)) =
                (path.parent(), path.file_name().and_then(|n| n.to_str()))
            {
                parents
                    .entry(parent.to_owned())
                    .or_default()
                    .insert(name.to_owned());
            }
        }
        for (parent, names) in parents {
            let Ok(parent) = dunce::canonicalize(parent) else {
                continue;
            };
            self.dirty(&parent, names);
            // Recursive operations can create a direct child of an observed ancestor too.
            let ancestors: Vec<_> = parent
                .ancestors()
                .skip(1)
                .filter(|p| self.folders.contains_key(*p))
                .collect();
            for folder in ancestors {
                if let Some(child) = parent
                    .strip_prefix(folder)
                    .ok()
                    .and_then(|p| p.components().next())
                    .and_then(|p| p.as_os_str().to_str())
                {
                    self.dirty(folder, std::iter::once(child.to_owned()));
                }
            }
        }
    }
    fn take_capture(&mut self, folder: &Path, id: u64) -> Option<Capture> {
        let state = self.folders.get_mut(folder)?;
        if state.capture.as_ref()?.id != id {
            return None;
        }
        state.capture.take()
    }
    fn invalidate(&mut self, folder: &Path) {
        self.pending.remove(folder);
        if let Some(state) = self.folders.get_mut(folder) {
            state.baseline = None;
            state.capture = None;
        }
        self.remove_unwatched(folder);
    }
    fn remove_unwatched(&mut self, folder: &Path) {
        if self
            .folders
            .get(folder)
            .is_some_and(|s| s.watcher.is_none() && s.capture.is_none())
        {
            self.folders.remove(folder);
        }
    }
    fn dirty(&mut self, folder: &Path, names: impl IntoIterator<Item = String>) {
        if is_legacy_folder(folder) {
            return;
        }
        let mut capture = self
            .folders
            .get_mut(folder)
            .and_then(|state| state.capture.as_mut());
        let pending = self.pending.entry(folder.to_owned()).or_default();
        for name in names {
            if rows::ignored(&self.db, folder, &name) {
                continue;
            }
            if let Some(capture) = &mut capture {
                capture.touched.insert(name.clone());
            }
            pending.insert(name);
        }
    }
    fn read_changes(
        folder: &Path,
        names: HashSet<String>,
    ) -> Result<HashMap<String, Option<Entry>>> {
        names
            .into_iter()
            .map(|name| {
                let entry = directory::named_entry(folder, &name)?;
                Ok((name, entry))
            })
            .collect()
    }
    fn snapshot(
        &mut self,
        folder: &Path,
        rows: &[Entry],
        mut touched: HashSet<String>,
        stamp: Stamp,
    ) -> Result<()> {
        if let Some(pending) = self.pending.remove(folder) {
            touched.extend(pending);
        }
        let changes = Self::read_changes(folder, touched)?;
        rows::sync(&self.db, folder, Some(rows), changes)?;
        if let Some(state) = self.folders.get_mut(folder) {
            state.baseline = Some(stamp);
        }
        self.remove_unwatched(folder);
        Ok(())
    }
    fn flush(&mut self, folder: &Path) -> Result<()> {
        let Some(names) = self.pending.remove(folder) else {
            return Ok(());
        };
        if names.is_empty() {
            return Ok(());
        }
        // Clear trust first so a failed stat or transaction forces an authoritative retry.
        let prior = self.folders.get_mut(folder).and_then(|s| s.baseline.take());
        let stamp = Stamp::read(folder)?;
        let changes = Self::read_changes(folder, names)?;
        rows::sync(&self.db, folder, None, changes)?;
        if let (Some(state), Some(previous)) = (self.folders.get_mut(folder), prior) {
            #[cfg(unix)]
            if previous.identity != stamp.identity {
                state.capture = None;
                return Ok(());
            }
            #[cfg(not(unix))]
            let _ = previous;
            state.baseline = Some(stamp);
        }
        Ok(())
    }
    fn query(&mut self, folder: &Path, args: &Value) -> Result<Value> {
        self.flush(folder)?;
        let stamp = Stamp::read(folder)?;
        if self.folders.get(folder).and_then(|s| s.baseline.as_ref()) != Some(&stamp) {
            self.invalidate(folder);
            let entries = directory::list(folder)?;
            self.snapshot(folder, &entries, HashSet::new(), stamp)?;
        }
        rows::query(&self.db, folder, args)
    }
}
