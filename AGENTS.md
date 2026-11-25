# Fenn Files development

Use the pinned Vitul CLI via `pnpm vitul`. `vitul.conf.json` is the desktop configuration source. `src-vitul/build.rs` derives the native configuration and compiles the macOS integration. The framework guides are [VITUL.md](VITUL.md) and [VITUL-zh_CN.md](VITUL-zh_CN.md).

- Keep the desktop layout and keyboard behavior aligned with the reference under `vender/fenn-file-flutter/`.
- The interface uses React, TypeScript, Tailwind CSS 4 and Lucide. `src/workspace.ts` defines the native bridge. `src/useFolder.ts` owns snapshots, filesystem events and directory cache lifetime.
- Implement filesystem and index behavior in `backend/src/tools/`. The native host in `src-vitul/src/` shares that code between UI commands and Agent OpenTool callbacks. `src/lib/agentos.ts` creates the SDK client for Gateway APIs. Frontend environment values are public.
- Keep directory enumeration off the UI thread and SQLite off the first-paint path. Keep list and grid rows virtualized. Verify the native directory benchmark when changing enumeration.
- Store preferences, folder views and sorting, file indexes and operation history in the application data directory’s single SQLite database. Never create or migrate legacy folder metadata. Keep the original Flutter sources in their archive.
- Use `pnpm check`, `pnpm build`, `cargo test --workspace --locked` and `pnpm vitul build` when verifying the relevant layers. Native UI behavior needs a host window.
