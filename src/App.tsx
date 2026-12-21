import {
  lazy,
  Suspense,
  useEffect,
  useLayoutEffect,
  useMemo,
  useReducer,
  useRef,
  useState,
  useSyncExternalStore,
  type MouseEvent,
  type ReactNode,
} from 'react'
import {
  ArrowLeft,
  ArrowRight,
  ArrowUp,
  Calculator,
  Check,
  ChevronRight,
  Clipboard,
  Copy,
  Ellipsis,
  Eye,
  EyeOff,
  FilePlus2,
  FolderInput,
  FolderOpen,
  FolderPlus,
  Grid2X2,
  HardDrive,
  Home,
  Info,
  List,
  MessageSquareQuote,
  PanelLeft,
  PanelRight,
  Pencil,
  Plus,
  RefreshCw,
  Radio,
  Scissors,
  Search,
  Settings2,
  Sparkles,
  Star,
  TerminalSquare,
  Trash2,
  Undo2,
  X,
} from 'lucide-react'
import { ModelTask, type ModelInfo } from 'agentos-sdk-ts'
import { imageAttachment, type Attachment } from './attachments'
import { supportsImageInput } from './AgentModelPicker'
import { AgentStatus } from './AgentStatus'
import { useAgentConnection } from './useAgentConnection'
import {
  useNearbySharing,
  NearbyPicker,
  TransferStatus,
  type ShareSelection,
} from './NearbyShare'
import { applyAppearance, getHostContext, subscribeHostContext } from './host-context'
import { Language, useT } from './i18n'
import { Details } from './Details'
import { FileView } from './FileView'
import { FileTypeAhead } from './lib/fileTypeAhead'
import { Settings } from './Settings'
import { TerminalPanel, type TerminalHandle } from './TerminalPanel'
import { Resizer, Sidebar, TabStrip } from './components/Chrome'
import { Modal, Popup, type Menu, type MenuItem, type Prompt } from './components/Overlays'
import { Tool } from './components/Tool'
import { defaultPreferences, type Preferences } from './preferences'
import { initialTabs, makeTab, tabPath, tabsReducer, type Tab } from './tabs'
import { byName, useFolder } from './useFolder'
import { useFolderSizes } from './useFolderSizes'
import {
  basename,
  defaultView,
  desktop,
  hosted,
  errorMessage,
  host,
  isDir,
  isImage,
  isRegularDirectory,
  join,
  parent,
  request,
  sizeText,
  type Entry,
  type Mutation,
  type Startup,
  type View,
} from './workspace'

const AgentPanel = lazy(() => import('./AgentPanel').then((m) => ({ default: m.AgentPanel })))
async function resolveStartupFolder(home: string, preferred: string) {
  if (!preferred || preferred === home) return home
  const resolved = await host.resolve(home, preferred).catch(() => null)
  return resolved?.directory ? resolved.path : home
}
export default function App() {
  const [startup, setStartup] = useState<Startup>(),
    [error, setError] = useState(''),
    [prefs, setPrefs] = useState(defaultPreferences),
    [initialFolder, setInitialFolder] = useState(''),
    savedStartupFolder = useRef(Promise.resolve('')),
    edited = useRef<Partial<Preferences>>({}),
    pending = useRef<Partial<Preferences>>({}),
    saving = useRef(false)
  function set(patch: Partial<Preferences>) {
    Object.assign(edited.current, patch)
    Object.assign(pending.current, patch)
    setPrefs((previous) => ({ ...previous, ...patch }))
    if (saving.current) return
    saving.current = true
    void (async () => {
      try {
        while (Object.keys(pending.current).length) {
          const next = pending.current
          pending.current = {}
          try {
            await host.savePreferences(next)
          } catch (e) {
            pending.current = { ...next, ...pending.current }
            setError(errorMessage(e))
            break
          }
        }
      } finally {
        saving.current = false
      }
    })()
  }
  async function getStartupFolder(home: string) {
    const saved = await savedStartupFolder.current
    return resolveStartupFolder(home, edited.current.home ?? saved)
  }
  const system = useSyncExternalStore(subscribeHostContext, getHostContext),
    zh = prefs.language === 'zh' || (prefs.language === 'system' && system.locale === 'zh-CN'),
    effective = prefs.theme === 'system' ? system.theme : prefs.theme
  useLayoutEffect(() => {
    applyAppearance(effective)
    document.documentElement.lang = zh ? 'zh-CN' : 'en'
  }, [effective, zh])
  useEffect(() => {
    if (!hosted || !startup) return
    const publish = () => void import('./agentos/runtime').then(({ sdk }) => sdk.postHostMessage({
      type: 'fenn:file-manager-state', source: 'fenn-files', locale: zh ? 'zh' : 'en', favorites: prefs.favorites,
    }))
    const requested = (event: MessageEvent) => {
      if (event.source === window.parent && event.data?.type === 'fenn:file-manager-state-request') publish()
    }
    publish()
    window.addEventListener('message', requested)
    return () => window.removeEventListener('message', requested)
  }, [startup, zh, prefs.favorites])
  useLayoutEffect(() => {
    const root = document.documentElement
    const syncWindowFocus = () => root.toggleAttribute('data-window-inactive', !document.hasFocus())
    syncWindowFocus()
    window.addEventListener('focus', syncWindowFocus)
    window.addEventListener('blur', syncWindowFocus)
    return () => {
      window.removeEventListener('focus', syncWindowFocus)
      window.removeEventListener('blur', syncWindowFocus)
      root.removeAttribute('data-window-inactive')
    }
  }, [])
  useEffect(() => {
    let active = true
    if (!desktop && !hosted) {
      setError('Open Fenn Files with the Vitul desktop host.')
      return
    }
    const boot = host.startup().then(async (v) => {
      const params = new URLSearchParams(location.search)
      const initial = hosted && (params.get('path') || params.get('initialPath'))
      if (initial) setInitialFolder(await resolveStartupFolder(v.home, initial))
      return v
    })
    const saved = host
      .preferences()
      .then((prefs) => {
        if (active) setPrefs({ ...defaultPreferences, ...prefs, ...edited.current })
        return prefs.home
      })
      .catch((e) => {
        if (active) setError(errorMessage(e))
        return ''
      })
    savedStartupFolder.current = saved
    void boot
      .then(async (v) => {
        if (!active) return
        setStartup(v)
        const preferred = await saved
        if (!active || !preferred || edited.current.home !== undefined || (hosted && /[?&](?:initialPath|path)=/.test(location.search))) return
        const folder = await resolveStartupFolder(v.home, preferred)
        if (active && edited.current.home === undefined) setInitialFolder(folder)
      })
      .catch((e) => {
        if (active) setError(errorMessage(e))
      })
    return () => {
      active = false
    }
  }, [])
  const t = useMemo(() => (en: string, cn: string) => (zh ? cn : en), [zh])
  return (
    <Language.Provider value={t}>
      {startup ? (
        <>
          <Explorer
            start={startup}
            initialFolder={initialFolder}
            getStartupFolder={() => getStartupFolder(startup.home)}
            prefs={prefs}
            set={set}
          />
          {error && (
            <div className="toast" role="alert">
              {error}
              <button aria-label={t('Dismiss', '关闭')} onClick={() => setError('')}>
                <X size={14} />
              </button>
            </div>
          )}
        </>
      ) : (
        <div className="launch">
          <FolderOpen />
          <strong>Fenn Files</strong>
          <p>{error || t('Opening…', '正在打开…')}</p>
        </div>
      )}
    </Language.Provider>
  )
}
function Explorer({
  start,
  initialFolder,
  getStartupFolder,
  prefs,
  set,
}: {
  start: Startup
  initialFolder: string
  getStartupFolder: () => Promise<string>
  prefs: Preferences
  set: (p: Partial<Preferences>) => void
}) {
  const t = useT(),
    mac = start.platform === 'macos',
    mod = mac ? '⌘' : 'Ctrl+'
  const [tabs, dispatch] = useReducer(tabsReducer, initialTabs, () => {
    const first = makeTab(initialFolder || start.home)
    return { items: [first], active: first.id, closed: [] }
  })
  const initialTab = useRef(tabs.active)
  const tab = tabs.items.find((v) => v.id === tabs.active)!,
    cwd = tab.settings ? '' : tabPath(tab),
    folder = useFolder(cwd)
  const [viewMap, setViews] = useState<Record<string, Partial<View>>>({}),
    view = useMemo(() => ({ ...defaultView, ...viewMap[cwd] }), [viewMap, cwd]),
    viewWrites = useRef(Promise.resolve())
  const [selection, select] = useState<Set<string>>(new Set()),
    anchor = useRef(''),
    typeAhead = useRef(new FileTypeAhead()),
    [focusRequest, setFocusRequest] = useState<{ name: string }>()
  const [clip, setClip] = useState({ paths: [] as string[], cut: false }),
    [canUndo, setCanUndo] = useState(false)
  const [left, setLeft] = useState(true),
    [right, setRight] = useState<'preview' | 'property' | 'agent' | null>(null),
    lastRight = useRef<'preview' | 'property' | 'agent'>('preview')
  const [agentOpened, setAgentOpened] = useState(false)
  const [terminal, setTerminal] = useState(false),
    [termHeight, setTermHeight] = useState(208),
    term = useRef<TerminalHandle>(null)
  const [menu, setMenu] = useState<Menu | null>(null),
    [prompt, setPrompt] = useState<Prompt | null>(null),
    [notice, setNotice] = useState('')
  const [editingPath, setEditingPath] = useState(false),
    [address, setAddress] = useState(cwd),
    addressRef = useRef<HTMLInputElement>(null),
    searchRef = useRef<HTMLInputElement>(null),
    scroll = useRef<HTMLDivElement>(null)
  const [volumes, setVolumes] = useState(start.volumes),
    [rev, setRev] = useState(0),
    navigation = useRef(0)
  const [draft, setDraft] = useState(''),
    draftRef = useRef<HTMLTextAreaElement>(null),
    [attachments, setAttachments] = useState<Attachment[]>([])
  const { connection, reconnect } = useAgentConnection(desktop || hosted)
  const sdk = connection.status === 'connected' ? connection.sdk : null,
    [models, setModels] = useState<ModelInfo[] | null>(null)
  const selectedModel = models?.find((m) => m.id === prefs.modelId)
  const [share, setShare] = useState<ShareSelection | null>(null)
  const sharing = useNearbySharing(sdk)
  useEffect(() => {
    let live = true
    void host
      .undoStatus()
      .then((id) => {
        if (live) setCanUndo(id !== null)
      })
      .catch(() => {})
    return () => {
      live = false
    }
  }, [])
  useEffect(() => {
    let active = true
    setModels(null)
    if (sdk)
      void sdk.modelkit
        .listModelsByTask(ModelTask.chat)
        .then((value) => {
          if (active) setModels(value.filter((m) => m.id && m.name.trim()))
        })
        .catch(() => {
          if (active) setModels([])
        })
    return () => {
      active = false
    }
  }, [sdk])
  useEffect(() => {
    const refresh = () =>
      void host
        .volumes()
        .then(setVolumes)
        .catch(() => {})
    window.addEventListener('focus', refresh)
    const id = setInterval(refresh, 12000)
    return () => {
      clearInterval(id)
      window.removeEventListener('focus', refresh)
    }
  }, [])
  useEffect(() => {
    if (!notice) return
    const id = setTimeout(() => setNotice(''), 6500)
    return () => clearTimeout(id)
  }, [notice])
  useLayoutEffect(() => {
    setAddress(cwd)
    setEditingPath(false)
    select(new Set())
    anchor.current = ''
    typeAhead.current.reset()
    setFocusRequest(undefined)
    setMenu(null)
  }, [cwd, tab.id])
  useEffect(() => {
    if (!cwd) return
    let active = true
    void host
      .view(cwd)
      .then((v) => {
        if (active && v) setViews((map) => ({ ...map, [cwd]: { ...v, ...map[cwd] } }))
      })
      .catch(() => {})
    return () => {
      active = false
    }
  }, [cwd])
  useEffect(() => {
    if (editingPath) {
      addressRef.current?.focus()
      addressRef.current?.select()
    }
  }, [editingPath])
  useEffect(() => {
    if (initialFolder && navigation.current === 0) {
      dispatch({ type: 'initialFolder', id: initialTab.current, value: initialFolder })
    }
  }, [initialFolder])
  function fail(e: unknown) {
    setNotice(errorMessage(e))
  }
  function setView(patch: Partial<View>) {
    setViews((map) => ({ ...map, [cwd]: { ...map[cwd], ...patch } }))
    viewWrites.current = viewWrites.current.then(() => host.saveView(cwd, patch)).catch(fail)
  }
  const matching = useMemo(() => {
    const query = tab.filter.trim().toLocaleLowerCase(),
      src = tab.resultNames ? folder.rows.filter((r) => tab.resultNames!.has(r[0])) : folder.rows
    return !query && prefs.hidden
      ? src
      : src.filter(
          (r) =>
            (prefs.hidden || tab.resultNames || (!r[0].startsWith('.') && !r[0].startsWith('~$'))) &&
            (!query || r[0].toLocaleLowerCase().includes(query)),
        )
  }, [folder.rows, tab.filter, tab.resultNames, prefs.hidden])
  const calculateSizes = prefs.calculateFolderSizes && view.viewMode === 'list'
  const folderSizes = useFolderSizes(
    calculateSizes && matching.some(isRegularDirectory) ? cwd : '',
    matching,
    rev,
  )
  const sortSizes = view.listSortColumn === 'size' ? folderSizes : undefined
  const visible = useMemo(() => {
    let rows = matching
    if (view.viewMode === 'grid') return [...rows.filter(isDir), ...rows.filter((r) => !isDir(r))]
    if (view.listSortColumn === 'size') {
      const size = (row: Entry) => (isDir(row) ? (sortSizes?.get(row[0]) ?? -1) : row[2])
      rows = [...rows].sort((a, b) => size(a) - size(b) || byName(a, b))
    } else if (view.listSortColumn !== 'name') {
      const i = view.listSortColumn === 'createdTime' ? 3 : 4
      rows = [...rows].sort((a, b) => a[i] - b[i] || byName(a, b))
    }
    return view.listSortAscending ? rows : [...rows].reverse()
  }, [matching, view, sortSizes])
  const selected = useMemo(
    () => (selection.size ? visible.filter((r) => selection.has(r[0])) : []),
    [visible, selection],
  )
  const selectedPaths = useMemo(() => selected.map((row) => join(cwd, row[0])), [selected, cwd])
  const now = useRef({ cwd, tab: tab.id })
  now.current = { cwd, tab: tab.id }
  function add(path?: string, after = tabs.active) {
    navigation.current++
    const open = (folder: string) => dispatch({ type: 'add', tab: makeTab(folder), after })
    if (path === undefined) void getStartupFolder().then(open)
    else open(path)
  }
  function go(path: string) {
    navigation.current++
    if (tab.settings) {
      add(path)
      return
    }
    dispatch({ type: 'navigate', id: tabs.active, value: path })
  }
  function close(ids: string[]) {
    dispatch({ type: 'close', ids, fallback: makeTab(prefs.home || start.home) })
  }
  function settings() {
    const existing = tabs.items.find((x) => x.settings)
    if (existing) dispatch({ type: 'select', id: existing.id })
    else dispatch({ type: 'add', tab: { ...makeTab(''), settings: true } })
  }
  function inspect(mode: 'preview' | 'property' | 'agent') {
    if (mode === 'agent') setAgentOpened(true)
    lastRight.current = mode
    setRight(mode)
  }
  function favorite(path: string) {
    set({
      favorites: prefs.favorites.includes(path)
        ? prefs.favorites.filter((p) => p !== path)
        : [...prefs.favorites, path],
    })
  }
  function refresh() {
    folder.refresh()
    setRev((v) => v + 1)
  }
  async function addressGo(value: string) {
    const seq = ++navigation.current,
      id = tabs.active
    try {
      const result = await host.resolve(cwd || start.home, value)
      if (seq !== navigation.current || now.current.tab !== id) return
      if (result.directory) go(result.path)
      else await host.openFile(result.path)
      setEditingPath(false)
    } catch (e) {
      fail(e)
    }
  }
  async function openRow(r: Entry, newTab = false) {
    const p = join(cwd, r[0])
    if ((r[1] & 2) !== 0) {
      try {
        const result = await host.resolve(cwd, r[0])
        if (result.directory) {
          if (newTab) add(result.path)
          else go(result.path)
        } else await host.openFile(result.path)
        return
      } catch {
        /* fall through */
      }
    }
    if (isDir(r)) {
      if (newTab) add(p)
      else go(p)
    } else void host.openFile(p).catch(fail)
  }
  function pickRow(row: Entry, e?: { shiftKey: boolean; metaKey: boolean; ctrlKey: boolean }) {
    const name = row[0]
    if (e?.shiftKey && anchor.current) {
      const a = visible.findIndex((r) => r[0] === anchor.current),
        b = visible.findIndex((r) => r[0] === name)
      if (a >= 0) {
        const range = visible.slice(Math.min(a, b), Math.max(a, b) + 1).map((r) => r[0])
        select(new Set(e.metaKey || e.ctrlKey ? [...selection, ...range] : range))
        return
      }
    }
    anchor.current = name
    if (e?.metaKey || e?.ctrlKey)
      select((old) => {
        const next = new Set(old)
        if (next.has(name)) next.delete(name)
        else next.add(name)
        return next
      })
    else select(new Set([name]))
  }
  async function mutate(op: Mutation) {
    const at = cwd
    try {
      const result = await host.mutate(op)
      setCanUndo(result.canUndo)
      if (now.current.cwd === at) {
        if (op.action === 'undo') refresh()
        else {
          const affected = [...(op.paths ?? []), ...result.paths]
            .filter((p) => parent(p) === at)
            .map(basename)
          if (affected.length) folder.updateNames(affected)
        }
        if (['create', 'mkdir', 'rename', 'copy', 'move'].includes(op.action)) {
          const names = result.paths.filter((p) => parent(p) === at).map(basename)
          if (names.length) {
            select(new Set(names))
            anchor.current = names[0]
            setFocusRequest({ name: names[0] })
          }
        }
        if (op.action === 'delete' || op.action === 'trash')
          select((prev) => new Set([...prev].filter((n) => !result.paths.includes(join(at, n)))))
      }
      if (result.errors.length) fail(result.errors.join('\n'))
      return result
    } catch (e) {
      fail(e)
    }
  }
  function make(folder: boolean) {
    setPrompt({
      title: folder ? t('New Folder', '新建文件夹') : t('New File', '新建文件'),
      initial: folder ? t('Untitled folder', '未命名文件夹') : t('Untitled.txt', '未命名.txt'),
      confirm: t('Create', '创建'),
      submit: (name) => void mutate({ action: folder ? 'mkdir' : 'create', directory: cwd, name }),
    })
  }
  function rename(r: Entry) {
    setPrompt({
      title: t('Rename', '重命名'),
      initial: r[0],
      confirm: t('Rename', '重命名'),
      submit: (name) => void mutate({ action: 'rename', paths: [join(cwd, r[0])], name }),
    })
  }
  function remove(paths: string[], permanent = false) {
    if (!paths.length) return
    const title = permanent ? t('Permanently Delete?', '永久删除？') : t('Move to Trash?', '移到废纸篓？')
    setPrompt({
      title,
      description:
        paths.length === 1 ? paths[0] : t(`${paths.length} selected items`, `已选择 ${paths.length} 个项目`),
      confirm: permanent ? t('Delete Permanently', '永久删除') : t('Move to Trash', '移到废纸篓'),
      danger: true,
      submit: () => void mutate({ action: permanent ? 'delete' : 'trash', paths }),
    })
  }
  function copy(paths: string[], cut: boolean) {
    setClip({ paths, cut })
  }
  async function paste(dir = cwd) {
    if (!clip.paths.length) return
    const result = await mutate({ action: clip.cut ? 'move' : 'copy', paths: clip.paths, directory: dir })
    if (clip.cut && result) {
      const remaining = result.items.filter((item) => item.error).map((item) => item.source)
      setClip((current) => (current === clip ? { paths: remaining, cut: !!remaining.length } : current))
    }
  }
  function transfer(paths: string[], dir: string, copy: boolean) {
    void mutate({ action: copy ? 'copy' : 'move', paths, directory: dir })
  }
  function quote(text: string) {
    inspect('agent')
    setDraft((old) => (old ? old + '\n' + text : text))
    setTimeout(() => draftRef.current?.focus(), 0)
  }
  function quoteRows(rows: Entry[]) {
    quote(rows.map((r) => `\`${join(cwd, r[0])}\` (${isDir(r) ? 'folder' : sizeText(r[2])})`).join('\n'))
  }
  const item = (
    label: string,
    run: () => void,
    icon?: ReactNode,
    extra: Partial<MenuItem> = {},
  ): MenuItem => ({ label, run, icon, ...extra })
  function at(e: MouseEvent, items: MenuItem[]) {
    e.preventDefault()
    e.stopPropagation()
    setMenu({ x: e.clientX, y: e.clientY, items })
  }
  function favoriteItem(p: string) {
    return item(
      prefs.favorites.includes(p)
        ? t('Remove from Favorites', '取消收藏')
        : t('Add to Favorites', '添加到收藏夹'),
      () => favorite(p),
      <Star />,
    )
  }
  function terminalOpen(p: string) {
    term.current?.open(p)
  }
  function tabContext(e: MouseEvent, target?: Tab) {
    const index = target ? tabs.items.indexOf(target) : -1
    at(
      e,
      target
        ? [
            item(
              t('New Tab to the Right', '在右侧新建标签页'),
              () => add(target.settings ? undefined : tabPath(target), target.id),
              <Plus />,
            ),
            ...(!target.settings ? [favoriteItem(tabPath(target))] : []),
            item(t('Close Tab', '关闭标签页'), () => close([target.id]), <X />, { line: true }),
            item(
              t('Close Other Tabs', '关闭其他标签页'),
              () => close(tabs.items.filter((v) => v !== target).map((v) => v.id)),
              undefined,
              { disabled: tabs.items.length < 2 },
            ),
            item(
              t('Close Tabs to the Right', '关闭右侧标签页'),
              () => close(tabs.items.slice(index + 1).map((v) => v.id)),
              undefined,
              { disabled: index === tabs.items.length - 1 },
            ),
          ]
        : [
            item(t('New Tab', '新建标签页'), () => add(), <Plus />),
            item(
              t('Reopen Closed Tab', '重新打开关闭的标签页'),
              () => dispatch({ type: 'reopen' }),
              <Undo2 />,
              { disabled: !tabs.closed.length },
            ),
          ],
    )
  }
  function locationMenu(e: MouseEvent, p: string) {
    at(e, [
      item(t('Open in New Tab', '在新标签页打开'), () => add(p), <FolderOpen />),
      favoriteItem(p),
      item(t('Set as Startup Folder', '设为启动目录'), () => set({ home: p }), <Home />),
      item(t('Open in Terminal', '在终端中打开'), () => terminalOpen(p), <TerminalSquare />),
    ])
  }
  async function openWith(p: string, x: number, y: number) {
    if (start.platform === 'windows') {
      await request('choose_application', { path: p })
      return
    }
    const apps = await host.apps(p)
    setMenu({
      x,
      y,
      items: [
        ...apps.map((a) =>
          item(
            a.name + (a.isDefault ? t(' (Default)', '（默认）') : ''),
            () => void request('open_with', { path: p, appPath: a.path }).catch(fail),
          ),
        ),
        item(
          t('Choose Application…', '选择应用…'),
          () =>
            void host
              .pick(false)
              .then((app) => {
                if (app) return request('open_with', { path: p, appPath: app })
              })
              .catch(fail),
          <FolderOpen />,
          { line: !!apps.length },
        ),
      ],
    })
  }
  function fileMenu(e: MouseEvent, r?: Entry) {
    const rows = r ? (selection.has(r[0]) ? selected : [r]) : [],
      paths = rows.map((v) => join(cwd, v[0])),
      p = paths[0],
      one = rows.length === 1,
      x = e.clientX,
      y = e.clientY
    if (r && !selection.has(r[0])) {
      select(new Set([r[0]]))
      anchor.current = r[0]
    }
    if (!r) {
      select(new Set())
      at(e, [
        item(t('New Folder…', '新建文件夹…'), () => make(true), <FolderPlus />),
        item(t('New File…', '新建文件…'), () => make(false), <FilePlus2 />),
        item(t('Paste', '粘贴'), () => void paste(), <Clipboard />, {
          disabled: !clip.paths.length,
          shortcut: mod + 'V',
        }),
        item(t('Undo', '撤销'), () => void mutate({ action: 'undo' }), <Undo2 />, { disabled: !canUndo }),
        item(t('Open Terminal Here', '在此打开终端'), () => terminalOpen(cwd), <TerminalSquare />, {
          line: true,
        }),
        item(t('Properties', '属性'), () => inspect('property'), <Info />),
      ])
      return
    }
    const items: MenuItem[] = []
    if (one) {
      items.push(item(t('Open', '打开'), () => openRow(r), <FolderOpen />))
      if (isDir(r)) {
        items.push(
          item(t('Open in New Tab', '在新标签页打开'), () => add(p), <Plus />),
          favoriteItem(p),
          item(
            t('Open in System Terminal', '在系统终端打开'),
            () => void request('open_in_terminal', { path: p }).catch(fail),
            <TerminalSquare />,
          ),
        )
      } else
        items.push(
          item(t('Open With…', '打开方式…'), () => void openWith(p, x, y).catch(fail), <FolderInput />),
        )
      items.push(
        item(t('Preview', '预览'), () => inspect('preview'), <Eye />, { shortcut: 'Space' }),
        item(t('Rename…', '重命名…'), () => rename(r), <Pencil />, { shortcut: 'F2' }),
      )
    }
    const fileManager = mac
      ? { label: t('Reveal in Finder', '在访达中显示'), icon: 'finder.png' }
      : start.platform === 'windows'
        ? { label: t('Open in Explorer', '在资源管理器中打开'), icon: 'file-explorer.svg' }
        : { label: t('Show in File Manager', '在系统文件管理器中显示'), icon: null }
    items.push(
      item(t('Copy', '复制'), () => copy(paths, false), <Copy />, {
        line: items.length > 0,
        shortcut: mod + 'C',
      }),
      item(t('Cut', '剪切'), () => copy(paths, true), <Scissors />, { shortcut: mod + 'X' }),
      item(t('Move to Trash', '移到废纸篓'), () => remove(paths), <Trash2 />, { danger: true }),
      item(
        t('Nearby Transfer', '附近传输'),
        () => {
          scroll.current?.focus({ preventScroll: true })
          setShare({ paths, folders: rows.filter(isDir).length })
        },
        <Radio />,
        { line: true },
      ),
      item(
        fileManager.label,
        () => void Promise.all(paths.map((p) => host.reveal(p))).catch(fail),
        fileManager.icon ? (
          <img
            src={`${import.meta.env.BASE_URL}icons/file-managers/${fileManager.icon}`}
            width={14}
            height={14}
            alt=""
            draggable={false}
          />
        ) : (
          <HardDrive />
        ),
        { line: true },
      ),
      item(t('Reference in Agent', '引用到助手'), () => quoteRows(rows), <MessageSquareQuote />, {
        line: true,
      }),
    )
    if (one && isImage(r[0]) && supportsImageInput(selectedModel))
      items.push(
        item(
          t('Attach Image to Agent', '添加图片到助手'),
          () =>
            void imageAttachment(p)
              .then((v) => {
                setAttachments((old) => [...old, v])
                inspect('agent')
              })
              .catch(fail),
          <Plus />,
        ),
      )
    items.push(item(t('Properties', '属性'), () => inspect('property'), <Info />))
    at(e, items)
  }
  function toggleTerminal() {
    if (hosted) void request('open_in_terminal', { path: cwd }).catch(fail)
    else setTerminal(!terminal)
  }
  function more(e: MouseEvent) {
    at(e, [
      item(t('New Folder…', '新建文件夹…'), () => make(true), <FolderPlus />),
      item(
        t('Open Folder…', '打开文件夹…'),
        () =>
          void host
            .pick(true)
            .then((p) => {
              if (p) go(p)
            })
            .catch(fail),
        <FolderOpen />,
      ),
      item(
        t('Show Hidden Files', '显示隐藏文件'),
        () => set({ hidden: !prefs.hidden }),
        prefs.hidden ? <Check /> : <EyeOff />,
        { line: true },
      ),
      item(
        t('Calculate All Sizes', '计算所有大小'),
        () => set({ calculateFolderSizes: !prefs.calculateFolderSizes }),
        <Calculator />,
        { checked: prefs.calculateFolderSizes, checkType: 'checkbox' },
      ),
      item(t('Terminal', '终端'), toggleTerminal, <TerminalSquare />, { line: true }),
      item(t('Settings', '设置'), settings, <Settings2 />),
    ])
  }
  useEffect(() => {
    function key(e: KeyboardEvent) {
      const mod = e.metaKey || e.ctrlKey,
        k = e.key.toLowerCase(),
        el = e.target as HTMLElement
      if (
        e.defaultPrevented ||
        e.isComposing ||
        prompt ||
        menu ||
        document.querySelector('dialog[open]') ||
        el.closest('.terminal-screen')
      )
        return
      const typing = el.isContentEditable || !!el.closest('input,textarea,select')
      if (mod && k === 'l' && !tab.settings) {
        e.preventDefault()
        setEditingPath(true)
        return
      }
      if (mod && k === 't') {
        e.preventDefault()
        if (e.shiftKey) dispatch({ type: 'reopen' })
        else add()
        return
      }
      if (mod && k === 'w') {
        e.preventDefault()
        close([tab.id])
        return
      }
      if (mod && k === ',') {
        e.preventDefault()
        settings()
        return
      }
      if (typing || el.closest('.agent-panel, .office-preview, .code-preview') || tab.settings) return
      const match = typeAhead.current.match(e, visible)
      if (match) {
        e.preventDefault()
        pickRow(match)
        setFocusRequest({ name: match[0] })
        scroll.current?.focus({ preventScroll: true })
        return
      }
      const paths = selected.map((v) => join(cwd, v[0])),
        row = selected[0]
      if (mod && k === 'a') {
        e.preventDefault()
        select(new Set(visible.map((r) => r[0])))
        return
      }
      if (mod && k === 'f') {
        e.preventDefault()
        searchRef.current?.focus()
        return
      }
      if ((mod && k === 'r') || k === 'f5') {
        e.preventDefault()
        refresh()
        return
      }
      if (mod && k === '.' && e.shiftKey) {
        e.preventDefault()
        set({ hidden: !prefs.hidden })
        return
      }
      if (mod && k === 'z') {
        e.preventDefault()
        void mutate({ action: 'undo' })
        return
      }
      if (mod && (k === 'c' || k === 'x') && paths.length) {
        e.preventDefault()
        copy(paths, k === 'x')
        return
      }
      if (mod && k === 'v') {
        e.preventDefault()
        void paste()
        return
      }
      if (mod && e.shiftKey && k === 'n') {
        e.preventDefault()
        make(true)
        return
      }
      if (k === 'f2' && selected.length === 1) {
        e.preventDefault()
        rename(row)
        return
      }
      if (k === 'delete' || (k === 'backspace' && mod)) {
        if (paths.length) {
          e.preventDefault()
          remove(paths, e.shiftKey)
        }
        return
      }
      if (k === ' ' && row) {
        e.preventDefault()
        if (right === 'preview') setRight(null)
        else inspect('preview')
        return
      }
      if (
        ((k === 'enter' && !el.closest('button,a[href],[role=tab]')) ||
          (mac && e.metaKey && (k === 'arrowdown' || k === 'o'))) &&
        selected.length === 1
      ) {
        e.preventDefault()
        openRow(row, e.shiftKey)
        return
      }
      if ((mod || e.altKey) && ['arrowleft', 'arrowright', '[', ']'].includes(k)) {
        e.preventDefault()
        dispatch({ type: 'travel', id: tab.id, step: k === 'arrowleft' || k === '[' ? -1 : 1 })
        return
      }
      if ((k === 'backspace' && !mod && !e.altKey && !e.shiftKey) || (mod && k === 'arrowup')) {
        e.preventDefault()
        const up = parent(cwd)
        if (up !== cwd) go(up)
        return
      }
      if (k === 'escape') {
        select(new Set())
        return
      }
      if (k === 'f4' || (e.ctrlKey && k === '`')) {
        e.preventDefault()
        setTerminal(!terminal)
        return
      }
      if (k.startsWith('arrow') && visible.length) {
        e.preventDefault()
        const cols =
          view.viewMode === 'grid' ? Math.max(1, Math.floor((scroll.current?.clientWidth ?? 750) / 124)) : 1
        const delta = k === 'arrowup' ? -cols : k === 'arrowdown' ? cols : k === 'arrowleft' ? -1 : 1,
          from = visible.findIndex((v) => v[0] === (focusRequest?.name || row?.[0]))
        const next = visible[Math.max(0, Math.min(visible.length - 1, from < 0 ? 0 : from + delta))]
        pickRow(next, e)
        setFocusRequest({ name: next[0] })
      }
    }
    const reset = () => typeAhead.current.reset()
    window.addEventListener('keydown', key)
    window.addEventListener('pointerdown', reset, true)
    window.addEventListener('blur', reset)
    return () => {
      window.removeEventListener('keydown', key)
      window.removeEventListener('pointerdown', reset, true)
      window.removeEventListener('blur', reset)
    }
  })
  const locale = document.documentElement.lang
  function refreshed(paths: string[], canUndo: boolean) {
    setCanUndo(canUndo)
    const current = now.current.cwd
    const names = paths.filter((p) => parent(p) === current).map(basename)
    if (names.length) folder.updateNames(names)
    setRev((v) => v + 1)
  }
  const panel = (
    <AgentPanel
      config={{ modelId: prefs.modelId }}
      models={models ?? []}
      selectedModel={selectedModel}
      modelsLoading={!!sdk && models === null}
      setModel={(modelId) => set({ modelId })}
      draft={draft}
      setDraft={setDraft}
      draftRef={draftRef}
      attachments={attachments}
      setAttachments={setAttachments}
      scopeKey={tab.id + '|' + cwd}
      mainSelection={selection}
      selectedPaths={selectedPaths}
      showFiles={(folder, paths) => {
        const resultTab = makeTab(folder)
        resultTab.resultNames = new Set(paths.map(basename))
        navigation.current++
        dispatch({ type: 'add', tab: resultTab, after: tabs.active })
      }}
      context={() => ({
        workspace: cwd,
        cwd,
        navigate: (p, newTab) => (newTab ? add(p) : go(p)),
        terminal: async (p, input) => {
          if (!term.current) throw new Error('Terminal unavailable')
          await term.current.input(p, input)
        },
        changed: refreshed,
      })}
      connection={connection}
      reveal={() => inspect('agent')}
      close={() => setRight(null)}
    />
  )
  const currentPath = cwd || start.home,
    locationSegments: string[] = []
  for (let p = cwd; p; ) {
    locationSegments.unshift(p)
    const up = parent(p)
    if (up === p) break
    p = up
  }
  return (
    <div className="app-shell">
      <TabStrip
        tabs={tabs}
        mac={mac}
        choose={(id) => dispatch({ type: 'select', id })}
        close={(id) => close([id])}
        add={() => add()}
        menu={setMenu}
        onContext={tabContext}
      />
      <div className="explorer-layout" hidden={!!tab.settings}>
        <nav className="toolbar" aria-label={t('Navigation', '导航')}>
          <Tool label={t('Toggle Sidebar', '切换侧栏')} onClick={() => setLeft(!left)} pressed={left}>
            <PanelLeft />
          </Tool>
          <span className="toolbar-rule" />
          <Tool
            label={t('Back', '后退')}
            disabled={!tab.index}
            onClick={() => dispatch({ type: 'travel', id: tab.id, step: -1 })}
          >
            <ArrowLeft />
          </Tool>
          <Tool
            label={t('Forward', '前进')}
            disabled={tab.index === tab.history.length - 1}
            onClick={() => dispatch({ type: 'travel', id: tab.id, step: 1 })}
          >
            <ArrowRight />
          </Tool>
          <Tool
            label={t('Up One Folder', '上级目录')}
            disabled={parent(cwd) === cwd}
            onClick={() => go(parent(cwd))}
          >
            <ArrowUp />
          </Tool>
          <Tool label={t('Refresh', '刷新')} onClick={refresh}>
            <RefreshCw className={folder.busy ? 'spin' : ''} />
          </Tool>
          <div className="path-bar" onDoubleClick={() => setEditingPath(true)}>
            {editingPath ? (
              <form
                onSubmit={(e) => {
                  e.preventDefault()
                  void addressGo(address)
                }}
              >
                <input
                  ref={addressRef}
                  aria-label={t('Folder Path', '目录路径')}
                  value={address}
                  onChange={(e) => setAddress(e.target.value)}
                  onBlur={() => setEditingPath(false)}
                  onKeyDown={(e) => {
                    if (e.key === 'Escape') setEditingPath(false)
                  }}
                />
              </form>
            ) : (
              <>
                <button
                  className="path-edit"
                  title={t('Edit Path', '编辑路径')}
                  onClick={() => {
                    setAddress(cwd)
                    setEditingPath(true)
                  }}
                >
                  <FolderOpen />
                </button>
                <div className="crumbs">
                  {locationSegments.slice(-4).map((p, i) => (
                    <span key={p}>
                      {i > 0 && <ChevronRight />}
                      <button onClick={() => (p === cwd ? setEditingPath(true) : go(p))}>
                        {p === start.home ? t('Home', '个人目录') : basename(p)}
                      </button>
                    </span>
                  ))}
                </div>
                <button
                  className="path-space"
                  aria-label={t('Edit Folder Path', '编辑目录路径')}
                  onClick={() => setEditingPath(true)}
                />
              </>
            )}
          </div>
          <Tool label={t('New Folder', '新建文件夹')} onClick={() => make(true)}>
            <FolderPlus />
          </Tool>
          <div className="segmented" role="group" aria-label={t('File View', '文件视图')}>
            <Tool
              label={t('List View', '列表视图')}
              pressed={view.viewMode === 'list'}
              onClick={() => setView({ viewMode: 'list' })}
            >
              <List />
            </Tool>
            <Tool
              label={t('Grid View', '网格视图')}
              pressed={view.viewMode === 'grid'}
              onClick={() => setView({ viewMode: 'grid' })}
            >
              <Grid2X2 />
            </Tool>
          </div>
          <label className="filter">
            <Search />
            <input
              ref={searchRef}
              value={tab.filter}
              placeholder={t('Filter Files', '筛选文件')}
              aria-label={t('Filter Files', '筛选文件')}
              onChange={(e) => dispatch({ type: 'filter', id: tab.id, value: e.target.value })}
            />
            {tab.filter && (
              <button onClick={() => dispatch({ type: 'filter', id: tab.id, value: '' })}>
                <X />
              </button>
            )}
          </label>
          <Tool
            label={t('Toggle Inspector', '切换检查器')}
            pressed={!!right}
            onClick={() => (right ? setRight(null) : inspect(lastRight.current))}
          >
            <PanelRight />
          </Tool>
          <button
            className="icon-button"
            aria-label={t('More Actions', '更多操作')}
            title={t('More Actions', '更多操作')}
            onClick={more}
          >
            <Ellipsis />
          </button>
        </nav>
        <div className="panes">
          {left && (
            <>
              <div className="left-wrap" style={{ width: prefs.leftWidth }}>
                <Sidebar
                  start={{ ...start, volumes }}
                  prefs={prefs}
                  set={set}
                  cwd={cwd}
                  go={go}
                  settings={settings}
                  context={locationMenu}
                  eject={(p) =>
                    void request('eject', { path: p })
                      .then(() => host.volumes())
                      .then(setVolumes)
                      .catch(fail)
                  }
                  footer={<AgentStatus connection={connection} reconnect={reconnect} />}
                  drop={transfer}
                  addFavorite={() => {
                    if (!prefs.favorites.includes(cwd)) favorite(cwd)
                  }}
                />
              </div>
              <Resizer
                value={prefs.leftWidth}
                min={152}
                max={360}
                onChange={(v) => set({ leftWidth: v })}
                label={t('Sidebar Width', '侧栏宽度')}
              />
            </>
          )}
          <main className="files">
            {tab.resultNames && (
              <div className="result-heading">
                <button
                  className="secondary result-scope"
                  onClick={() => dispatch({ type: 'allFiles', id: tab.id })}
                >
                  <Search />
                  {t('Agent Results', '助手搜索结果')}
                  <X />
                </button>
              </div>
            )}
            <FileView
              path={cwd}
              rows={visible}
              view={view}
              folderSizes={calculateSizes ? folderSizes : undefined}
              selected={selection}
              cut={clip.cut ? clip.paths : []}
              busy={folder.busy}
              error={folder.error}
              filter={tab.filter}
              locale={locale}
              scroll={scroll}
              focusRequest={focusRequest}
              onSelect={pickRow}
              setSelection={select}
              onOpen={openRow}
              onMenu={fileMenu}
              onSort={(c) =>
                setView({
                  listSortColumn: c,
                  listSortAscending: view.listSortColumn === c ? !view.listSortAscending : true,
                })
              }
              onDrop={transfer}
            />
            <footer className="statusbar">
              <span>
                {visible.length.toLocaleString()} {t('items', '项')}
                {tab.filter && ' / ' + folder.rows.length.toLocaleString()}
                {selected.length > 0 &&
                  ' · ' + t(`${selected.length} selected`, `已选择 ${selected.length} 项`)}
              </span>
              <span className="grow" />
              <TransferStatus sharing={sharing} fail={fail} />
              <Tool label={t('Terminal', '终端')} pressed={terminal} onClick={toggleTerminal}>
                <TerminalSquare />
              </Tool>
              <Tool
                label={t('Fenn Agent', '文件助手')}
                className="agent-entry"
                pressed={right === 'agent'}
                onClick={() => inspect('agent')}
              >
                <Sparkles aria-hidden="true" />
              </Tool>
            </footer>
          </main>
          {right && (
            <Resizer
              value={prefs.rightWidth}
              min={230}
              max={Math.min(500, innerWidth * 0.52)}
              invert
              onChange={(v) => set({ rightWidth: v })}
              label={t('Inspector Width', '检查器宽度')}
            />
          )}
          <aside className="inspector" hidden={!right} style={{ width: prefs.rightWidth }}>
            <div className="inspector-tabs">
              {(['preview', 'property', 'agent'] as const).map((p, i) => (
                <button
                  key={p}
                  data-pane={p}
                  className={right === p ? 'active' : ''}
                  onClick={() => inspect(p)}
                >
                  {[<Eye />, <Info />, <Sparkles />][i]}
                  {[t('Preview', '预览'), t('Properties', '属性'), t('Agent', '助手')][i]}
                </button>
              ))}
            </div>
            {right && right !== 'agent' && (
              <Details mode={right} cwd={cwd} selection={selected} clipboard={clip} revision={rev} />
            )}
            <div className="agent-wrap" hidden={right !== 'agent'}>
              {agentOpened && <Suspense fallback={null}>{panel}</Suspense>}
            </div>
          </aside>
        </div>
        {terminal && (
          <Resizer
            axis="y"
            value={termHeight}
            min={115}
            max={Math.max(145, innerHeight - 235)}
            invert
            onChange={setTermHeight}
            label={t('Terminal Height', '终端高度')}
          />
        )}
        <div hidden={!terminal} style={{ height: termHeight, flexShrink: 0 }}>
          <TerminalPanel
            ref={term}
            visible={terminal && !tab.settings}
            cwd={currentPath}
            show={() => setTerminal(true)}
            hide={() => setTerminal(false)}
            quote={quote}
            fail={fail}
          />
        </div>
      </div>
      {tab.settings && (
        <Settings
          prefs={prefs}
          set={set}
          start={start}
          menu={menu}
          setMenu={setMenu}
          fail={fail}
        />
      )}
      {menu && <Popup menu={menu} close={() => setMenu(null)} />}
      {prompt && <Modal key={prompt.title} prompt={prompt} close={() => setPrompt(null)} />}
      {share && (
        <NearbyPicker
          selection={share}
          connection={connection}
          send={sharing.send}
          close={() => setShare(null)}
        />
      )}
      {notice && (
        <div className="toast" role="status">
          {notice}
          <Tool label={t('Dismiss', '关闭')} onClick={() => setNotice('')}>
            <X />
          </Tool>
        </div>
      )}
    </div>
  )
}
