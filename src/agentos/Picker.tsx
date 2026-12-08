import { useEffect, useRef, useState, useSyncExternalStore } from 'react'
import { ArrowLeft, ArrowUp, Folder, Grid2X2, List, Search } from 'lucide-react'
import { FileView } from '../FileView'
import { Tool } from '../components/Tool'
import { Language } from '../i18n'
import { applyAppearance, getHostContext, subscribeHostContext } from '../host-context'
import { basename, defaultView, join, parent, type View } from '../workspace'
import {
  entryMatchesAccept,
  parsePickerConfig,
  pickerFileFromEntry,
  postPickerResult,
} from './picker-protocol'
import { listing, row, type HostEntry } from './files'
import { sdk } from './runtime'
import './picker.css'

const params = new URLSearchParams(location.search)
const config = parsePickerConfig(params)
export default function Picker() {
  const context = useSyncExternalStore(subscribeHostContext, getHostContext)
  const t = (en: string, zh: string) => (context.locale.startsWith('zh') ? zh : en)
  const [path, setPath] = useState(config.initialPath ?? ''),
    [home, setHome] = useState('')
  const [entries, setEntries] = useState<HostEntry[]>([]),
    [current, setCurrent] = useState('')
  const [selected, select] = useState(new Set<string>()),
    [error, fail] = useState('')
  const [busy, loading] = useState(true),
    [filter, search] = useState(''),
    [name, rename] = useState(config.suggestedName)
  const [view, setView] = useState<View>(defaultView),
    [history, setHistory] = useState<string[]>([])
  const scroll = useRef<HTMLDivElement>(null),
    anchor = useRef(''),
    finished = useRef(false)
  const [favorites, setFavorites] = useState<string[]>(() => {
    try {
      const a =
        JSON.parse(params.get('favorites') ?? 'null') ??
        JSON.parse(localStorage.getItem('fenn:vitul:preferences') ?? '{}').favorites
      return Array.isArray(a) ? a.filter((v) => typeof v === 'string') : []
    } catch {
      return []
    }
  })
  useEffect(() => {
    const sync = (event: MessageEvent) => {
      if (window.parent === window || event.source !== window.parent) return
      const data = event.data
      if (
        data?.type === 'fenn:file-manager-state' &&
        data.source === 'fenn-files' &&
        Array.isArray(data.favorites)
      )
        setFavorites(
          data.favorites.filter((p: unknown): p is string => typeof p === 'string' && p.startsWith('/')),
        )
    }
    window.addEventListener('message', sync)
    if (window.parent !== window)
      sdk.postHostMessage({ type: 'fenn:file-manager-state-request', source: 'fenn-files' })
    return () => window.removeEventListener('message', sync)
  }, [])
  useEffect(() => {
    applyAppearance(context.theme)
    document.documentElement.lang = context.locale
  }, [context])
  useEffect(() => {
    let live = true
    loading(true)
    fail('')
    select(new Set())
    setEntries([])
    setCurrent('')
    anchor.current = ''
    listing(path || undefined)
      .then((result) => {
        if (live) {
          setCurrent(result.path)
          setHome(result.defaultPath)
          setEntries(result.entries)
        }
      })
      .catch((e) => {
        if (live) fail(String(e))
      })
      .finally(() => {
        if (live) loading(false)
      })
    return () => {
      live = false
    }
  }, [path])
  const mode = config.mode
  function cancel() {
    if (finished.current || mode === 'browse') return
    finished.current = true
    postPickerResult(config, { mode, ok: false, canceled: true, paths: [], files: [] })
  }
  useEffect(() => {
    const key = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !document.querySelector('[data-agentos-confirm]')) cancel()
    }
    window.addEventListener('keydown', key)
    return () => window.removeEventListener('keydown', key)
  }, [])
  function navigate(next: string) {
    if (next !== current) {
      setHistory([...history, current])
      setPath(next)
      search('')
    }
  }
  const allowed = entries.filter(
    (e) =>
      !e.name.startsWith('.') &&
      (mode !== 'open' || entryMatchesAccept(e, config.accept)) &&
      (mode !== 'directory' || e.kind === 'directory') &&
      e.name.toLowerCase().includes(filter.toLowerCase()),
  )
  const value = (e: HostEntry) =>
    view.listSortColumn === 'size'
      ? (e.size ?? 0)
      : Date.parse(view.listSortColumn === 'createdTime' ? e.createdAt : e.modifiedAt)
  allowed.sort(
    (a, b) =>
      Number(b.kind === 'directory') - Number(a.kind === 'directory') ||
      (view.listSortAscending ? 1 : -1) *
        (view.listSortColumn === 'name'
          ? a.name.localeCompare(b.name, context.locale, { numeric: true })
          : value(a) - value(b)),
  )
  async function finish(names = selected) {
    if (finished.current || busy || !current || mode === 'browse') return
    const files = allowed.filter((e) => names.has(e.name))
    if (mode === 'save') {
      const leaf = name.trim()
      if (!leaf || leaf === '.' || leaf === '..' || /[\/\\\0]/.test(leaf))
        return fail(t('Enter a file name.', '请输入文件名。'))
      const existing = entries.find((e) => e.name === leaf)
      if (existing?.kind === 'directory') return fail(t('A folder has this name.', '已有同名文件夹。'))
      if (
        existing &&
        !(await sdk.confirmAction({ message: t('Replace the existing file?', '替换现有文件？') }))
      )
        return
      if (finished.current) return
      const savePath = join(current, leaf)
      finished.current = true
      postPickerResult(config, {
        mode,
        ok: true,
        canceled: false,
        paths: [savePath],
        files: [{ path: savePath, name: leaf, kind: 'file' }],
        savePath,
      })
    } else if (mode === 'directory') {
      const directoryPath = files[0]?.path ?? current
      finished.current = true
      postPickerResult(config, {
        mode,
        ok: true,
        canceled: false,
        paths: [directoryPath],
        files: [],
        directoryPath,
      })
    } else {
      const pick = files.filter((e) => e.kind !== 'directory')
      if (!pick.length) return
      const result = (config.multiple ? pick : pick.slice(0, 1)).map(pickerFileFromEntry)
      finished.current = true
      postPickerResult(config, {
        mode,
        ok: true,
        canceled: false,
        paths: result.map((f) => f.path),
        files: result,
      })
    }
  }
  return (
    <Language.Provider value={t}>
      <div className="app-shell fenn-picker">
        <div className="explorer-layout">
          <nav className="toolbar">
            <Tool
              label={t('Back', '后退')}
              disabled={!history.length}
              onClick={() => {
                setPath(history[history.length - 1])
                setHistory(history.slice(0, -1))
              }}
            >
              <ArrowLeft />
            </Tool>
            <Tool
              label={t('Up one folder', '上级目录')}
              disabled={!current || current === parent(current)}
              onClick={() => navigate(parent(current))}
            >
              <ArrowUp />
            </Tool>
            <form
              className="path-bar"
              onSubmit={(e) => {
                e.preventDefault()
                const v = new FormData(e.currentTarget).get('path')
                if (typeof v === 'string' && v.startsWith('/')) navigate(v)
              }}
            >
              <input
                key={current}
                className="path-edit"
                name="path"
                aria-label={t('Folder path', '文件夹路径')}
                defaultValue={current}
              />
            </form>
            <Tool
              label={t('Change view', '切换视图')}
              onClick={() => setView({ ...view, viewMode: view.viewMode === 'list' ? 'grid' : 'list' })}
            >
              {view.viewMode === 'list' ? <Grid2X2 /> : <List />}
            </Tool>
            <label className="picker-search">
              <Search size={15} />
              <input
                value={filter}
                onChange={(e) => search(e.target.value)}
                aria-label={t('Search', '搜索')}
                placeholder={t('Search', '搜索')}
              />
            </label>
          </nav>
          <div className="panes">
            <aside className="sidebar">
              <div className="side-scroll">
                <section className="sidebar-section">
                  <div className="side-heading static">{t('Locations', '位置')}</div>
                  {[...new Set([home, '/', ...favorites])].filter(Boolean).map((p) => (
                    <div key={p} className={'place-row ' + (p === current ? 'current' : '')}>
                      <button onClick={() => navigate(p)} title={p}>
                        <Folder size={16} />
                        {p === home ? t('Home', '主目录') : basename(p) || '/'}
                      </button>
                    </div>
                  ))}
                </section>
              </div>
            </aside>
            <main className="picker-files">
              <FileView
                path={current}
                rows={allowed.map(row)}
                view={view}
                selected={selected}
                cut={[]}
                busy={busy}
                error={error}
                filter={filter}
                scroll={scroll}
                focusName=""
                locale={context.locale}
                onSelect={([n], e) => {
                  if (mode === 'save') rename(n)
                  if (config.multiple && e.shiftKey && anchor.current) {
                    const a = allowed.findIndex((f) => f.name === anchor.current),
                      b = allowed.findIndex((f) => f.name === n)
                    select(new Set(allowed.slice(Math.min(a, b), Math.max(a, b) + 1).map((f) => f.name)))
                  } else if (config.multiple && (e.metaKey || e.ctrlKey)) {
                    const s = new Set(selected)
                    if (s.has(n)) s.delete(n)
                    else s.add(n)
                    select(s)
                  } else select(new Set([n]))
                  anchor.current = n
                }}
                setSelection={(s) => select(config.multiple ? s : new Set([...s].slice(0, 1)))}
                onOpen={([n]) => {
                  const e = entries.find((v) => v.name === n)
                  if (e?.kind === 'directory') navigate(e.path)
                  else if (mode === 'open') void finish(new Set([n]))
                }}
                onMenu={(e) => e.preventDefault()}
                onSort={(k) =>
                  setView({
                    ...view,
                    listSortColumn: k,
                    listSortAscending: k !== view.listSortColumn || !view.listSortAscending,
                  })
                }
                onDrop={() => {}}
              />
            </main>
          </div>
          <form
            className="picker-actions"
            onSubmit={(e) => {
              e.preventDefault()
              void finish()
            }}
          >
            {mode === 'save' && (
              <input
                aria-label={t('File name', '文件名')}
                value={name}
                onChange={(e) => rename(e.target.value)}
                autoFocus
              />
            )}
            <span className="grow" />
            <button type="button" onClick={cancel}>
              {t('Cancel', '取消')}
            </button>
            <button
              className="primary"
              disabled={
                busy ||
                !current ||
                (mode === 'open' && !allowed.some((e) => selected.has(e.name) && e.kind !== 'directory'))
              }
            >
              {mode === 'save'
                ? t('Save', '保存')
                : mode === 'directory'
                  ? t('Choose folder', '选择文件夹')
                  : t('Open', '打开')}
            </button>
          </form>
        </div>
      </div>
    </Language.Provider>
  )
}
