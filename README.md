# Fenn Files

[简体中文](README-zh_CN.md)

A Vitul desktop file manager built with React, Rust, Tailwind CSS 4 and Lucide. The window combines tabbed navigation, locations and favorites, a virtualized list or grid, an inspector for previews and properties, and a file-aware Agent. The bottom panel supports multiple interactive terminal sessions. The interface supports English, Chinese and system appearance.

## Run locally

Install Node.js 22.13 or newer, pnpm 12.4.2 and a Rust toolchain. macOS builds require Xcode Command Line Tools.

```sh
pnpm install --frozen-lockfile
pnpm vitul dev
```

`pnpm build` builds the frontend. `pnpm vitul build` produces native bundles for the current platform. On macOS, the application is at `target/release/bundle/macos/Fenn Files.app` and the disk image is under `target/release/bundle/dmg/`.

On Windows, install the [Vitul desktop build prerequisites](https://v2.tauri.app/start/prerequisites/#windows), then run `pnpm install --frozen-lockfile` and `pnpm vitul build --bundles nsis --ci`. The x64 installer is in `target/release/bundle/nsis/` when using the default x64 Rust toolchain.

## Browsing

Use Cmd+L to edit the location, Cmd+F to filter a folder, and Space to preview a selection. Windows uses Ctrl for the location and filter shortcuts. The context menu includes file creation, rename, clipboard operations, Trash, undo and system applications.

In list or grid view, type `a` to select the first file or folder in display order whose name starts with `a`. Type `b` within one second to jump to the first name starting with `ab`. Matching ignores case. Pause for a second to start a new prefix.

In the file browser, Backspace goes up one folder, Enter opens the selected item, and F2 renames it. On macOS, Cmd+Down also opens the selected item.

Delete moves the selection to Trash and Shift+Delete permanently deletes it. Both ask for confirmation. On a compact Mac keyboard, use Fn+Backspace for forward Delete.

On macOS the Rust backend reads directory attributes in batches with `getattrlistbulk`. Both views render visible rows, filesystem events update affected names, and a manual refresh takes a new snapshot. The UI and Agent share a directory watcher. The index worker updates changed names in a transaction. It reconciles the directory on first use, after a missed event, or when the volume cannot be watched.

Settings, favorites, per-folder views and sorting, indexed file metadata and file operation history share one SQLite database. On macOS it is `~/Library/Application Support/com.litevar.fennFiles/app.db`. Existing `.fenn` folders are left in place. The application starts with fresh settings and builds its index from the filesystem.

## Agent

Start AgentOS Desktop to connect the inspector. The included `agentos-sdk-ts` client registers `com.litevar.fennFiles` and subscribes to the Gateway at `http://localhost:8888` by default. The Agent supports streamed replies, image attachments on compatible models and approval of file and terminal actions. File browsing works offline.

Ask the sidebar Agent to find files by name, type, size or modification date. Preview and check matches in the sidebar, or open them in a file-list tab. For a batch rename or move, review the proposed paths, choose the files to apply, then confirm. The result card can undo that batch. Undo history is stored in the application database.

Select files or folders, choose **Nearby Transfer**, and click the receiving device. Fenn uses the device-level DiscoveryKit and TransferKit APIs. The recipient accepts in AgentOS Desktop. Enable Nearby Transfer in AgentOS on both devices. Fenn shows progress when the Gateway returns a trackable session. The optional **Choose in AgentOS Desktop…** opens the local AgentOS picker.

To use another Gateway, set `VITE_AGENTOS_GATEWAY_URL` in `.env.local` and allow its origin under `connect-src` in both CSP entries in `vitul.conf.json`. Frontend configuration ships with the application.

## Verification

```sh
pnpm check
node --test tests/*.test.mjs
cargo test --workspace --locked
cargo bench -p fenn-core --bench directory --locked
```

The benchmark creates temporary directories of 1,000 and 10,000 empty files. It reports the first indexed query, then the median of nine warm samples after two warm-ups for filtered queries, enumeration with name sorting, and a rename followed by an indexed query. Window timings also include IPC and WebView rendering.

## Source

- `src/` contains the React interface, directory updates and Agent session handling. `src/lib/file-tools.json` defines the file tools offered to the Agent.
- `backend/src/tools/` contains filesystem operations, indexing, preview readers, PTY sessions and application storage. `src-vitul/` exposes the shared implementation through native IPC.
- The original Flutter project is archived in Git under `vender/fenn-file-flutter/`. Its local `chatkit_dart` dependency expects a sibling checkout next to this repository. [Flutter source archive](https://gitlab.litevar.com:90/litevar/jan/fenn-files/-/tree/e8d6952e04c5445d6ef1865030eb7bc47ad6d345/vender/fenn-file-flutter)
