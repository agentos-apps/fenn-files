CREATE TABLE IF NOT EXISTS preferences (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    theme TEXT NOT NULL DEFAULT 'system' CHECK (theme IN ('system', 'light', 'dark')),
    language TEXT NOT NULL DEFAULT 'system' CHECK (language IN ('system', 'en', 'zh')),
    show_hidden INTEGER NOT NULL DEFAULT 0,
    home TEXT NOT NULL DEFAULT '',
    left_width REAL NOT NULL DEFAULT 230 CHECK (left_width > 0),
    right_width REAL NOT NULL DEFAULT 300 CHECK (right_width > 0),
    folders_collapsed INTEGER NOT NULL DEFAULT 0,
    favorites_collapsed INTEGER NOT NULL DEFAULT 0,
    model_id TEXT NOT NULL DEFAULT '',
    calculate_folder_sizes INTEGER NOT NULL DEFAULT 0
);
INSERT OR IGNORE INTO preferences(id) VALUES(1);
CREATE TABLE IF NOT EXISTS favorites (
    position INTEGER PRIMARY KEY,
    path TEXT NOT NULL UNIQUE
);
CREATE TABLE IF NOT EXISTS folder_views (
    folder TEXT PRIMARY KEY,
    mode TEXT NOT NULL DEFAULT 'list' CHECK (mode IN ('list', 'grid')),
    sort_column TEXT NOT NULL DEFAULT 'name' CHECK (sort_column IN ('name', 'createdTime', 'updatedTime', 'size')),
    ascending INTEGER NOT NULL DEFAULT 1
) WITHOUT ROWID;
CREATE TABLE IF NOT EXISTS indexed_folders (
    folder TEXT PRIMARY KEY
) WITHOUT ROWID;
CREATE TABLE IF NOT EXISTS files (
    folder TEXT NOT NULL REFERENCES indexed_folders(folder) ON DELETE CASCADE,
    name TEXT NOT NULL,
    ext TEXT NOT NULL,
    is_directory INTEGER NOT NULL,
    size INTEGER NOT NULL,
    mtime_ms INTEGER NOT NULL,
    indexed_at_ms INTEGER NOT NULL,
    PRIMARY KEY(folder, name)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS files_by_time ON files(folder, mtime_ms DESC, name);
CREATE INDEX IF NOT EXISTS files_by_name ON files(folder, name COLLATE NOCASE, name);
CREATE TABLE IF NOT EXISTS operations (
    id INTEGER PRIMARY KEY,
    ts_ms INTEGER NOT NULL,
    folder TEXT NOT NULL,
    actor TEXT NOT NULL,
    action TEXT NOT NULL,
    source TEXT NOT NULL,
    destination TEXT,
    error TEXT
);
CREATE INDEX IF NOT EXISTS operations_by_folder ON operations(folder, ts_ms);
CREATE TABLE IF NOT EXISTS undo_groups (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    entries TEXT NOT NULL
);
