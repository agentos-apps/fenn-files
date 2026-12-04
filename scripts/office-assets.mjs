import { cp, mkdir } from 'node:fs/promises'
import { createRequire } from 'node:module'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const require = createRequire(import.meta.url)
const dist = dirname(require.resolve('@zrimo/viewer/styles.css'))
const target = fileURLToPath(new URL('../public/vendor/zrimo/', import.meta.url))

// PDF, image and text previews have their own renderers. Ship the Office runtime assets.
const assets = ['assets/legacy/index.js', 'assets/legacy/index_bg.wasm', 'workers/legacy-converter-worker.js', 'fonts']
const notices = ['LICENSE-APACHE', 'LICENSE-MIT', 'THIRD_PARTY_NOTICES.md']
await Promise.all([
  ...assets.map(async (asset) => {
    const destination = join(target, asset)
    await mkdir(dirname(destination), { recursive: true })
    await cp(join(dist, asset), destination, { recursive: true })
  }),
  ...notices.map(async (notice) => {
    await mkdir(target, { recursive: true })
    await cp(join(dirname(dist), notice), join(target, notice))
  }),
])
