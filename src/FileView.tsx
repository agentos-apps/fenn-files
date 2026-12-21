import {
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
  type MouseEvent,
  type PointerEvent,
  type RefObject,
} from 'react'
import { ArrowDown, ArrowUp, FolderOpen, LoaderCircle, SearchX } from 'lucide-react'
import { EntryIcon } from './FileIcon'
import { useT } from './i18n'
import { entryIconPath, isDir, isRegularDirectory, join, sizeText, type Entry, type View } from './workspace'
export const dragType = 'application/x-fenn-files'
export function readDrag(data: DataTransfer) {
  try {
    return JSON.parse(data.getData(dragType)) as string[]
  } catch {
    return []
  }
}
type Props = {
  path: string
  rows: Entry[]
  view: View
  folderSizes?: ReadonlyMap<string, number | null>
  selected: Set<string>
  cut: string[]
  busy: boolean
  error: string
  filter: string
  onSelect: (row: Entry, e: { shiftKey: boolean; metaKey: boolean; ctrlKey: boolean }) => void
  setSelection: (names: Set<string>) => void
  onOpen: (row: Entry) => void
  onMenu: (e: MouseEvent, row?: Entry) => void
  onSort: (col: View['listSortColumn']) => void
  onDrop: (paths: string[], directory: string, copy: boolean) => void
  scroll: RefObject<HTMLDivElement | null>
  // Each request can reveal the same item again after the user scrolls away.
  focusRequest?: { name: string }
  locale: string
}
export function FileView(p: Props) {
  const t = useT(),
    grid = p.view.viewMode === 'grid',
    calculatingSize = t('Calculating Size…', '正在计算大小…')
  const [viewport, setViewport] = useState({ w: 800, h: 600, top: 0 }),
    [dragOver, setDragOver] = useState('')
  const [widths, setWidths] = useState([44, 20, 20, 16]),
    [rect, setRect] = useState<{ x: number; y: number; w: number; h: number } | null>(null)
  const box = useRef<{ x: number; y: number; previous: Set<string> } | null>(null)
  const cols = grid ? Math.max(1, Math.floor(viewport.w / 124)) : 1,
    rowHeight = grid ? 108 : 35,
    inset = grid ? 8 : 0
  const count = Math.ceil(p.rows.length / cols),
    top = viewport.top - inset,
    start = Math.max(0, Math.min(count - 1, Math.floor(top / rowHeight) - 5)),
    end = Math.min(count, Math.ceil((top + viewport.h) / rowHeight) + 5)
  const dateFormat = useRef<{ key: string; format: Intl.DateTimeFormat } | null>(null)
  if (dateFormat.current?.key !== p.locale)
    dateFormat.current = {
      key: p.locale,
      format: new Intl.DateTimeFormat(p.locale, { dateStyle: 'short', timeStyle: 'short' }),
    }
  const date = (n: number) => (n ? dateFormat.current!.format.format(n) : '—')
  useLayoutEffect(() => {
    const el = p.scroll.current
    if (!el) return
    const update = () => setViewport({ w: el.clientWidth, h: el.clientHeight, top: el.scrollTop })
    update()
    const ro = new ResizeObserver(update)
    ro.observe(el)
    el.addEventListener('scroll', update, { passive: true })
    return () => {
      ro.disconnect()
      el.removeEventListener('scroll', update)
    }
  }, [p.scroll])
  useLayoutEffect(() => {
    if (p.scroll.current) p.scroll.current.scrollTop = 0
  }, [p.path, grid])
  useEffect(() => {
    const request = p.focusRequest
    if (!request) return
    const el = p.scroll.current,
      index = p.rows.findIndex((r) => r[0] === request.name)
    if (index < 0 || !el) return
    const y = inset + Math.floor(index / cols) * rowHeight
    if (y < el.scrollTop) el.scrollTop = y
    else if (y + rowHeight > el.scrollTop + el.clientHeight) el.scrollTop = y + rowHeight - el.clientHeight
  }, [p.focusRequest, cols, rowHeight, inset])
  function resize(e: PointerEvent, index: number) {
    e.preventDefault()
    e.stopPropagation()
    const base = [...widths],
      x = e.clientX,
      el = e.currentTarget as HTMLElement
    el.setPointerCapture(e.pointerId)
    const move = (event: globalThis.PointerEvent) => {
      const diff = Math.max(
        8 - base[index],
        Math.min(base[index + 1] - 8, ((event.clientX - x) * 100) / viewport.w),
      )
      const next = [...base]
      next[index] += diff
      next[index + 1] -= diff
      setWidths(next)
    }
    el.addEventListener('pointermove', move)
    el.addEventListener('lostpointercapture', () => el.removeEventListener('pointermove', move), {
      once: true,
    })
  }
  function pos(e: PointerEvent) {
    const el = p.scroll.current!,
      bounds = el.getBoundingClientRect()
    return { x: e.clientX - bounds.left, y: e.clientY - bounds.top + el.scrollTop }
  }
  function boxMove(e: PointerEvent) {
    if (!box.current) return
    const { x, y } = pos(e),
      a = box.current
    const left = Math.min(x, a.x),
      top = Math.min(y, a.y),
      w = Math.abs(x - a.x),
      h = Math.abs(y - a.y)
    if (w + h < 4) return
    setRect({ x: left, y: top, w, h })
    const names = new Set(a.previous),
      cellW = viewport.w / cols,
      first = Math.max(0, Math.floor((top - inset) / rowHeight)),
      last = Math.floor((top + h - inset) / rowHeight)
    for (let row = first; row <= last; row++) {
      for (
        let c = Math.max(0, Math.floor(left / cellW));
        c <= Math.min(cols - 1, Math.floor((left + w) / cellW));
        c++
      ) {
        const r = p.rows[row * cols + c]
        if (r) names.add(r[0])
      }
    }
    p.setSelection(names)
  }
  const template = widths.map((v) => v + '%').join(' ')
  const titles: [View['listSortColumn'], string][] = [
    ['name', t('Name', '名称')],
    ['createdTime', t('Date Created', '创建时间')],
    ['updatedTime', t('Date Modified', '修改时间')],
    ['size', t('Size', '大小')],
  ]
  return (
    <div
      className="file-view"
      onContextMenu={(e) => {
        if (!e.defaultPrevented) p.onMenu(e)
      }}
    >
      {!grid && (
        <div className="list-head" style={{ gridTemplateColumns: template }}>
          {titles.map(([key, label], i) => (
            <div key={key}>
              <button type="button" onClick={() => p.onSort(key)}>
                <span>{label}</span>
                {p.view.listSortColumn === key && (p.view.listSortAscending ? <ArrowUp /> : <ArrowDown />)}
              </button>
              {i < 3 && (
                <span role="separator" className="column-resizer" onPointerDown={(e) => resize(e, i)} />
              )}
            </div>
          ))}
        </div>
      )}
      <div
        ref={p.scroll}
        className="file-scroll"
        tabIndex={0}
        role="listbox"
        aria-label={t('Files', '文件')}
        aria-multiselectable="true"
        onPointerDown={(e) => {
          if (e.button !== 0 || (e.target as HTMLElement).closest('[data-entry]')) return
          if (!e.metaKey && !e.ctrlKey) p.setSelection(new Set())
          if (grid) {
            const { x, y } = pos(e)
            box.current = { x, y, previous: e.metaKey || e.ctrlKey ? p.selected : new Set() }
            e.currentTarget.setPointerCapture(e.pointerId)
          }
        }}
        onPointerMove={boxMove}
        onPointerUp={() => {
          box.current = null
          setRect(null)
        }}
        onPointerCancel={() => {
          box.current = null
          setRect(null)
        }}
        onDragOver={(e) => {
          if (e.dataTransfer.types.includes(dragType)) e.preventDefault()
        }}
        onDrop={(e) => {
          if (e.defaultPrevented) return
          e.preventDefault()
          const paths = readDrag(e.dataTransfer)
          if (paths.length) p.onDrop(paths, p.path, e.altKey || e.ctrlKey)
        }}
      >
        {p.rows.length > 0 ? (
          <div className="virtual-space" style={{ height: count * rowHeight + inset * 2 }}>
            <div
              className={grid ? 'file-grid' : 'file-list'}
              style={{
                transform: `translateY(${inset + start * rowHeight}px)`,
                gridTemplateColumns: grid ? `repeat(${cols},minmax(0,1fr))` : undefined,
              }}
            >
              {p.rows.slice(start * cols, end * cols).map((r) => {
                const path = join(p.path, r[0]),
                  dir = isDir(r)
                const bytes = dir ? p.folderSizes?.get(r[0]) : r[2]
                const measuring = bytes === undefined && p.folderSizes !== undefined && isRegularDirectory(r)
                return (
                  <div
                    key={r[0]}
                    role="option"
                    aria-selected={p.selected.has(r[0])}
                    data-entry={r[0]}
                    className={[
                      'file-item',
                      grid ? 'tile' : 'row',
                      p.selected.has(r[0]) ? 'selected' : '',
                      dragOver === path ? 'drop-target' : '',
                      p.cut.includes(path) ? 'cut' : '',
                    ].join(' ')}
                    style={{ height: rowHeight, gridTemplateColumns: grid ? undefined : template }}
                    title={r[0]}
                    draggable
                    onMouseDown={(e) => {
                      if (e.button !== 0) return
                      p.scroll.current?.focus({ preventScroll: true })
                      if (!p.selected.has(r[0]) || e.metaKey || e.ctrlKey || e.shiftKey) p.onSelect(r, e)
                    }}
                    onClick={(e) => {
                      if (!e.metaKey && !e.ctrlKey && !e.shiftKey && p.selected.size > 1) p.onSelect(r, e)
                    }}
                    onDoubleClick={() => p.onOpen(r)}
                    onContextMenu={(e) => p.onMenu(e, r)}
                    onDragStart={(e) => {
                      const selected = p.selected.has(r[0])
                        ? Array.from(p.selected, (n) => join(p.path, n))
                        : [path]
                      e.dataTransfer.setData(dragType, JSON.stringify(selected))
                      if (import.meta.env.MODE === 'agentos') {
                        const files = selected.map(path => {
                          const name = path.slice(path.lastIndexOf('/') + 1)
                          const entry = p.rows.find(candidate => candidate[0] === name)
                          return { path, name, kind: entry && isDir(entry) ? 'directory' : 'file', size: entry?.[2] }
                        })
                        const data = JSON.stringify({type:'fenn:file-drag', source:'fenn-files', version:1, files})
                        e.dataTransfer.setData('application/x-fenn-files+json', data)
                        e.dataTransfer.setData('application/vnd.fenn.files+json', data)
                        e.dataTransfer.setData('text/plain', selected.join('\n'))
                      }
                      e.dataTransfer.effectAllowed = 'copyMove'
                    }}
                    onDragOver={(e) => {
                      if (dir && e.dataTransfer.types.includes(dragType)) {
                        e.preventDefault()
                        e.stopPropagation()
                        setDragOver(path)
                      }
                    }}
                    onDragLeave={() => setDragOver('')}
                    onDragEnd={() => setDragOver('')}
                    onDrop={(e) => {
                      if (!dir) return
                      const paths = readDrag(e.dataTransfer)
                      if (!paths.length) return
                      e.preventDefault()
                      e.stopPropagation()
                      setDragOver('')
                      p.onDrop(paths, path, e.altKey || e.ctrlKey)
                    }}
                  >
                    <span className="name-cell">
                      <EntryIcon path={entryIconPath(r)} directory={dir} />
                      <span>{r[0]}</span>
                    </span>
                    {!grid && (
                      <>
                        <span className="date-cell">{date(r[3])}</span>
                        <span className="date-cell">{date(r[4])}</span>
                        <span
                          className="size-cell"
                          title={measuring ? calculatingSize : undefined}
                        >
                          {measuring ? (
                            <span className="size-calculating" role="img" aria-label={calculatingSize}>
                              <span>.</span>
                              <span>.</span>
                              <span>.</span>
                            </span>
                          ) : bytes == null ? '—' : sizeText(bytes)}
                        </span>
                      </>
                    )}
                  </div>
                )
              })}
            </div>
            {rect && (
              <div
                className="selection-box"
                style={{ left: rect.x, top: rect.y, width: rect.w, height: rect.h }}
              />
            )}
          </div>
        ) : (
          <div className="empty-state">
            {p.busy ? <LoaderCircle className="spin" /> : p.filter ? <SearchX /> : <FolderOpen />}
            <strong>
              {p.error
                ? t('Could not open this folder', '无法打开目录')
                : p.busy
                  ? t('Opening folder…', '正在打开目录…')
                  : p.filter
                    ? t('No matching files', '没有匹配的文件')
                    : t('This folder is empty', '此文件夹为空')}
            </strong>
            {p.error && <small>{p.error}</small>}
          </div>
        )}
      </div>
    </div>
  )
}
