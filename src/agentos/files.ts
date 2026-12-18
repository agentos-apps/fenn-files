import { api, sdk } from './runtime'
import { defaultPreferences } from '../preferences'
import { basename, join, parent, type Entry, type Mutation, type Outcome } from '../workspace'
import { isText } from '../FileIcon'

export interface HostEntry {
  name: string
  path: string
  kind: string
  size?: number
  createdAt: string
  modifiedAt: string
  mimeType?: string
}
export const row = (e: HostEntry): Entry => [
  e.name,
  e.kind === 'directory' ? 1 : e.kind === 'link' ? 2 : 0,
  e.size ?? 0,
  Date.parse(e.createdAt) || 0,
  Date.parse(e.modifiedAt) || 0,
]
export async function listing(
  path?: string,
): Promise<{ path: string; defaultPath: string; entries: HostEntry[] }> {
  return api.fileManagerList({ path, showHidden: true })
}
export async function folderSize(path: string, signal: AbortSignal) {
  let total = 0
  const folders = [path]
  while (folders.length && !signal.aborted) {
    const { entries } = await listing(folders.pop()!)
    for (const entry of entries) {
      if (entry.name === '.fenn') continue
      if (entry.kind === 'directory') folders.push(entry.path)
      else if (entry.kind === 'file') total += entry.size ?? 0
    }
  }
  return signal.aborted ? null : total
}
export const volumes = async () =>
  (await api.fileManagerVolumes()).entries.map((e: HostEntry) => ({ path: e.path, ejectable: false }))
function stored(key: string) {
  return JSON.parse(localStorage.getItem('fenn:vitul:' + key) ?? '{}')
}
function save(key: string, patch: object) {
  localStorage.setItem('fenn:vitul:' + key, JSON.stringify({ ...stored(key), ...patch }))
}
const undo: (() => Promise<void>)[][] = []
async function mutate(op: Mutation): Promise<Outcome> {
  const paths: string[] = [],
    errors: string[] = [],
    steps: (() => Promise<void>)[] = []
  const items: Outcome['items'] = []
  if (
    op.name !== undefined &&
    (!op.name || op.name === '.' || op.name === '..' || /[\/\\\0]/.test(op.name))
  )
    throw Error('Invalid file name')
  if (op.action === 'undo') {
    const batch = undo[undo.length - 1]
    while (batch?.length) {
      await batch[batch.length - 1]()
      batch.pop()
    }
    undo.pop()
  } else {
    for (const source of op.paths ?? ['']) {
      let dest = op.destination || join(op.directory || parent(source), op.name || basename(source))
      try {
        if (
          (op.action === 'copy' || op.action === 'move') &&
          op.directory &&
          !op.destination &&
          !(op.action === 'move' && dest === source)
        ) {
          const used = new Set((await listing(op.directory)).entries.map((e) => e.name))
          const name = basename(source)
          const dot = name.lastIndexOf('.')
          const stem = dot > 0 ? name.slice(0, dot) : name
          const ext = dot > 0 ? name.slice(dot) : ''
          for (let i = 1; used.has(basename(dest)); i++)
            dest = join(op.directory, stem + ' (' + i + ')' + ext)
        }
        switch (op.action) {
          case 'create':
            if ((await listing(op.directory)).entries.some((e) => e.name === op.name))
              throw Error('File already exists')
            dest = (await api.fileManagerUpload(op.directory, op.name, new Blob([])).promise).entry.path
            break
          case 'mkdir':
            await api.fileManagerMkdir(dest)
            break
          case 'rename':
          case 'move':
            if (source !== dest) await api.fileManagerRename(source, dest)
            break
          case 'copy':
            await api.fileManagerCopy(source, dest)
            break
          case 'trash': {
            const { entry } = await api.fileManagerTrashMove(source)
            steps.push(() => api.fileManagerTrashRestore(entry.id))
            dest = source
            break
          }
          case 'delete':
            await api.fileManagerDelete(source, true)
            dest = source
            break
        }
        if ((op.action === 'rename' || op.action === 'move') && source !== dest)
          steps.push(() => api.fileManagerRename(dest, source))
        paths.push(dest)
        items.push({ source, destination: dest, error: null })
      } catch (e) {
        errors.push(String(e))
        items.push({ source, destination: null, error: String(e) })
      }
    }
    if (steps.length) undo.push(steps)
  }
  return { paths, errors, items, canUndo: undo.length > 0, undoId: undo.length || null }
}

export async function operation(name: string, args: Record<string, unknown>): Promise<unknown> {
  const path = String(args.path ?? '')
  switch (name) {
    case 'startup': {
      const { defaultPath: home, entries: children } = await listing()
      return {
        home,
        platform: 'linux',
        volumes: await volumes(),
        quick: [
          { name: 'Home', path: home },
          ...children
            .filter(
              (e) =>
                e.kind === 'directory' &&
                ['Desktop', 'Documents', 'Downloads', 'Music', 'Pictures', 'Movies', 'Videos'].includes(
                  e.name,
                ),
            )
            .map(({ name, path }) => ({ name, path })),
        ],
      }
    }
    case 'preferences':
      return { ...defaultPreferences, ...stored('preferences') }
    case 'savePreferences':
      return save('preferences', args.patch as object)
    case 'view':
      return stored('view:' + path)
    case 'saveView':
      return save('view:' + path, args.view as object)
    case 'volumes':
      return volumes()
    case 'resolve': {
      const e = await api.fileManagerStat(path.startsWith('/') ? path : join(String(args.cwd), path))
      return { path: e.path, directory: e.kind === 'directory' }
    }
    case 'stat':
      return row(await api.fileManagerStat(path))
    case 'folderInfo': {
      const { entries } = await listing(path)
      const folders = entries.filter((e) => e.kind === 'directory').length
      return { folders, files: entries.length - folders, sample: entries.slice(0, 8).map((e) => e.name) }
    }
    case 'mutate':
      return mutate(args as unknown as Mutation)
    case 'undoStatus':
      return undo.length || null
    case 'read': {
      const bytes: Blob = await api.fileManagerRead(path)
      const limit = Number(args.max_bytes ?? bytes.size)
      return { content: await bytes.slice(0, limit).text(), truncated: bytes.size > limit }
    }
    case 'open_file': {
      const file = await api.fileManagerStat(path)
      if (isText(path) || file.mimeType?.startsWith('text/')) {
        const request = sdk.requestFennFileOpen('cory-text', file)
        if (window.parent === window && location.protocol !== 'agentos-app:') {
          const url = new URL('/apps/cory-text/', location.href)
          url.searchParams.set('openPath', path)
          url.searchParams.set('openRequestId', request.requestId)
          window.open(url, '_blank', 'noopener')
        }
      } else window.open(api.fileManagerMediaUrl(path), '_blank', 'noopener')
      return
    }
    case 'list_open_with_apps':
      return []
    case 'legacyWordPreview':
    case 'thumbnail':
      return null
    case 'reveal':
      sdk.postHostMessage({ type: 'shell:open-app', appKey: 'file-manager', openPath: parent(path) })
      return
    case 'open_in_terminal':
      sdk.postHostMessage({ type: 'shell:open-app', appKey: 'terminal' })
      return
    default:
      throw new Error('This operation is unavailable in the AgentOS file service: ' + name)
  }
}
export const list = async (path: string) => (await listing(path)).entries.map(row)
export async function delta(path: string, names: string[]): Promise<[string, Entry | null][]> {
  const rows = new Map((await list(path)).map((e) => [e[0], e]))
  return names.map((n) => [n, rows.get(n) ?? null])
}
export async function pick(folder: boolean, image: boolean) {
  const result = await sdk.openServerFilePicker({
    mode: folder ? 'directory' : 'open',
    accept: image ? 'image/*' : '',
  })
  return result.ok ? (result.paths[0] ?? null) : null
}
