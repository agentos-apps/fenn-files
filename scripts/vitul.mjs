import { spawnSync } from 'node:child_process'
import { createRequire } from 'node:module'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('..', import.meta.url))
const require = createRequire(import.meta.url)
const cli = join(dirname(require.resolve('@litevar/vitul/package.json')), 'bin', 'vitul.js')
// Explicitly select the native crate so Vitul does not resolve the Flutter archive.
const result = spawnSync(process.execPath, [cli, ...process.argv.slice(2)], {
  cwd: root,
  env: { ...process.env, TAURI_APP_PATH: join(root, 'src-vitul'), TAURI_FRONTEND_PATH: root },
  stdio: 'inherit',
})
if (result.error) throw result.error
process.exitCode = result.status ?? 1
