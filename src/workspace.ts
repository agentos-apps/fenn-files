import type { Preferences } from './preferences'
import type { TransferFileInfo } from 'agentos-sdk-ts'
import { Channel, convertFileSrc, invoke, isTauri } from '@tauri-apps/api/core'
import { open } from '@tauri-apps/plugin-dialog'
import { openUrl } from '@tauri-apps/plugin-opener'

export type Entry = [
  name: string,
  kind: number,
  size: number,
  created: number,
  modified: number,
  iconName?: string,
]
export const KIND_ALIAS = 4
export const KIND_SHORTCUT = 8
export const isDir = (row: Entry) => (row[1] & 1) !== 0
export const isRegularDirectory = (row: Entry) => row[1] === 1
export const isAlias = (row: Entry) => (row[1] & KIND_ALIAS) !== 0
export const isShortcut = (row: Entry) => (row[1] & KIND_SHORTCUT) !== 0
export const isShellLink = (row: Entry) => isAlias(row) || isShortcut(row)
export const entryIconPath = (row: Entry) => (row[5] && row[5].length > 0 ? row[5] : row[0])
export const isImage = (p: string) => /\.(png|jpe?g|webp|gif|bmp|avif|ico|svg|tiff?|heic|heif)$/i.test(p)
const windowsPath = (path: string) => /^[A-Za-z]:|^\\\\/.test(path)
const separator = (path: string) => (windowsPath(path) ? '\\' : '/')
function normalized(path: string) {
  return windowsPath(path) ? path.split('/').join('\\') : path
}
export function basename(path: string) {
  const sep = separator(path),
    parts = normalized(path).split(sep).filter(Boolean)
  return parts[parts.length - 1] || path
}
export function join(dir: string, name: string) {
  const path = normalized(dir),
    sep = separator(dir)
  return path + (path.endsWith(sep) ? '' : sep) + name
}
export function parent(path: string) {
  const sep = separator(path),
    p = normalized(path)
  if (windowsPath(p)) {
    if (/^[A-Za-z]:\\?$/.test(p)) return p.slice(0, 2) + sep
    if (p.startsWith('\\\\') && p.split(sep).filter(Boolean).length <= 2) return p
  }
  const trimmed = p.endsWith(sep) ? p.slice(0, -1) : p
  const prefix = trimmed.slice(0, Math.max(0, trimmed.lastIndexOf(sep)))
  if (windowsPath(p) && prefix.endsWith(':')) return prefix + sep
  return prefix || sep
}
export const errorMessage = (error: unknown) => (error instanceof Error ? error.message : String(error))
export const sizeText = (n: number) =>
  n < 1024
    ? n + ' B'
    : n < 1048576
      ? (n / 1024).toFixed(1) + ' KB'
      : n < 1073741824
        ? (n / 1048576).toFixed(1) + ' MB'
        : (n / 1073741824).toFixed(1) + ' GB'
export interface AgentConfig {
  modelId: string
}
export interface VolumeMount {
  path: string
  ejectable: boolean
}
/** Accept legacy startup JSON (`string[]`) and `{ path, ejectable }[]`. */
export function normalizeVolumes(raw: unknown, platform = ''): VolumeMount[] {
  if (!Array.isArray(raw)) return []
  const out: VolumeMount[] = []
  const legacyEjectable = platform !== 'windows'
  for (const item of raw) {
    if (typeof item === 'string') {
      out.push({ path: item, ejectable: legacyEjectable })
      continue
    }
    if (item && typeof item === 'object' && typeof (item as VolumeMount).path === 'string') {
      const mount = item as VolumeMount
      out.push({ path: mount.path, ejectable: mount.ejectable === true })
    }
  }
  return out
}

let hostPlatform = ''
export interface Startup {
  home: string
  platform: string
  quick: { name: string; path: string }[]
  volumes: VolumeMount[]
}
export interface View {
  viewMode: 'list' | 'grid'
  listSortColumn: 'name' | 'createdTime' | 'updatedTime' | 'size'
  listSortAscending: boolean
}
export const defaultView: View = { viewMode: 'list', listSortColumn: 'name', listSortAscending: true }
export type Change = { names: string[]; rescan: boolean }
type FolderSize = [name: string, bytes: number | null]
export interface Mutation {
  action: 'mkdir' | 'create' | 'rename' | 'move' | 'copy' | 'delete' | 'trash' | 'undo'
  paths?: string[]
  directory?: string
  name?: string
  destination?: string
}
export type Outcome = {
  paths: string[]
  errors: string[]
  canUndo: boolean
  undoId: number | null
  items: { source: string; destination: string | null; error: string | null }[]
}
export type PlannedChange = {
  source: string
  destination: string
  stamp: string | null
  error: string | null
}
export type FileMatch = { path: string; name: string; is_directory: boolean; size: number; mtime_ms: number }
export type ShareManifest = {
  files: TransferFileInfo[]
  totalSize: number
  emptyFolders: number
  skippedEntries: number
  adjustsNames: boolean
}
export const hosted = import.meta.env?.MODE === 'agentos'
const hostedFiles = () => import('./agentos/files')
export const desktop = isTauri()
export const request = <T>(operation: string, args: Record<string, unknown> = {}) =>
  hosted ? hostedFiles().then(f => f.operation(operation, args) as Promise<T>) : invoke<T>('file_request', { operation, args })
const decoder = new TextDecoder()
let measurement = Date.now() * 1000
let folderMeasurement = Date.now() * 1000
let shareScan = Date.now() * 1000
export const host = {
  openNearbyDevicePicker: (paths: string[]) => request<void>('openNearbyDevicePicker', { paths }),
  prepareShare(paths: string[]) {
    const generation = ++shareScan
    return {
      result: request<ShareManifest | null>('prepareShare', { paths, generation }),
      cancel: () => request<void>('cancelShareScan', { generation }),
    }
  },
  startup: async () => {
    const boot = await request<Omit<Startup, 'volumes'> & { volumes?: unknown }>('startup')
    hostPlatform = boot.platform
    return { ...boot, volumes: normalizeVolumes(boot.volumes, boot.platform) }
  },
  preferences: () => request<Preferences>('preferences'),
  savePreferences: (patch: Partial<Preferences>) => request<void>('savePreferences', { patch }),
  list: async (path: string): Promise<Entry[]> => {
    if (hosted) return (await hostedFiles()).list(path)
    const data = await invoke<ArrayBuffer | number[]>('list_folder', { path })
    return JSON.parse(decoder.decode(data instanceof ArrayBuffer ? data : new Uint8Array(data)))
  },
  delta: (path: string, names: string[]) => hosted ? hostedFiles().then(f => f.delta(path, names)) : invoke<[string, Entry | null][]>('folder_delta', { path, names }),
  watch: async (path: string, onChange: (e: Change) => void, recursive = false) => {
    if (hosted) {
      const refresh = () => { if (!document.hidden) onChange({ rescan: true, names: [] }) }
      const timer = recursive ? undefined : setInterval(refresh, 5000)
      window.addEventListener('focus', refresh)
      return async () => { clearInterval(timer); window.removeEventListener('focus', refresh) }
    }
    const id = crypto.randomUUID(),
      events = new Channel<Change>()
    events.onmessage = onChange
    await invoke('watch_folder', { id, path, events, recursive })
    return () => invoke<void>('unwatch_folder', { id })
  },
  resolve: (cwd: string, path: string) =>
    request<{ path: string; directory: boolean }>('resolve', { cwd, path }),
  mutate: (op: Mutation) => request<Outcome>('mutate', { ...op }),
  applyChanges: (changes: PlannedChange[]) => request<Outcome>('applyReviewedChanges', { changes }),
  undoBatch: (id: number) => request<Outcome>('undoBatch', { id }),
  undoStatus: () => request<number | null>('undoStatus'),
  stat: (path: string) => request<Entry>('stat', { path }),
  readText: (path: string) =>
    request<{ content: string; truncated: boolean }>('read', { path, max_bytes: 256 * 1024, preview: true }),
  asset: async (path: string) => hosted ? (await import('./agentos/runtime')).api.fileManagerMediaUrl(path) as string : convertFileSrc(await request<string>('asset', { path })),
  legacyWordPreview: async (path: string) => {
    const converted = await request<string | null>('legacyWordPreview', { path })
    return converted ? convertFileSrc(converted) : null
  },
  thumbnail: async (path: string) => {
    const p = await request<string | null>('thumbnail', { path })
    return p ? convertFileSrc(p) : null
  },
  zip: (path: string) =>
    request<{ items: { name: string; directory: boolean; size: number }[]; total: number; size: number }>(
      'zip',
      { path },
    ),
  measure: (paths: string[]) =>
    hosted ? hostedFiles().then(async f => (await Promise.all(paths.map(p => f.operation('stat', { path: p }) as Promise<Entry>))).reduce((acc, e) => acc + e[2], 0)) : invoke<number | null>('measure_selection', { paths, generation: ++measurement }),
  async measureFolders(
    path: string,
    names: string[],
    signal: AbortSignal,
    onSizes: (sizes: FolderSize[]) => void,
  ) {
    if (hosted) {
      const { folderSize } = await hostedFiles()
      for (const name of names) {
        if (signal.aborted) return
        const size = await folderSize(join(path, name), signal).catch(() => null)
        onSizes([[name, size]])
      }
      return
    }
    if (signal.aborted) return
    const generation = ++folderMeasurement
    const cancel = () => {
      void invoke('measure_folder_sizes', {
        path, names: [], generation: ++folderMeasurement,
      }).catch(() => {})
    }
    signal.addEventListener('abort', cancel, { once: true })
    try {
      const batchSize = 8
      for (let i = 0; i < names.length && !signal.aborted; i += batchSize) {
        const sizes = await invoke<FolderSize[]>('measure_folder_sizes', {
          path,
          names: names.slice(i, i + batchSize),
          generation,
        })
        onSizes(sizes)
      }
    } finally {
      signal.removeEventListener('abort', cancel)
    }
  },
  folderInfo: (path: string) =>
    request<{ folders: number; files: number; sample: string[]; unavailable?: boolean }>(
      'folderInfo',
      { path },
    ),
  view: (path: string) => request<View | null>('view', { path }),
  saveView: (path: string, view: Partial<View>) => request<void>('saveView', { path, view }),
  volumes: () => request<unknown>('volumes').then((raw) => normalizeVolumes(raw, hostPlatform)),
  openFile: (path: string) => request('open_file', { path }),
  reveal: (path: string) => request('reveal', { path }),
  openUrl,
  pick: (folder: boolean, image = false) =>
    hosted ? hostedFiles().then(f => f.pick(folder, image)) : open({
      directory: folder,
      multiple: false,
      filters: image
        ? [{ name: 'Images', extensions: ['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp'] }]
        : undefined,
    }),
  apps: (path: string) =>
    request<{ name: string; path: string; isDefault: boolean }[]>('list_open_with_apps', { path }),
  agent: (root: string, cwd: string, name: string, params: Record<string, unknown>, outside = false) =>
    request<Record<string, unknown>>('agent', { root, cwd, name, params, outside }),
}
