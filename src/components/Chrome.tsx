import { useEffect, useRef, useState, type MouseEvent, type ReactNode } from 'react'
import { getCurrentWindow } from '@tauri-apps/api/window'
import {
  ChevronDown,
  ChevronRight,
  Disc3,
  Download,
  FileText,
  Film,
  Folder,
  HardDrive,
  House,
  Image,
  Monitor,
  Music2,
  Pin,
  Plus,
  Settings2,
  Search,
  X,
  ArrowUpFromLine,
} from 'lucide-react'
import { basename, desktop, type Startup } from '../workspace'
import { type Preferences } from '../preferences'
import { tabPath, type Tab, type Tabs } from '../tabs'
import { useT } from '../i18n'
import { Tool } from './Tool'
import { EntryIcon } from '../FileIcon'
import { dragType, readDrag } from '../FileView'
import type { Menu } from './Overlays'

export function TabStrip({
  tabs,
  mac,
  choose,
  close,
  add,
  menu,
  onContext,
}: {
  tabs: Tabs
  mac: boolean
  choose: (id: string) => void
  close: (id: string) => void
  add: () => void
  menu: (menu: Menu) => void
  onContext: (e: MouseEvent, tab?: Tab) => void
}) {
  const t = useT(),
    bar = useRef<HTMLDivElement>(null),
    [capacity, setCapacity] = useState(8)
  useEffect(() => {
    if (!bar.current) return
    const el = bar.current
    const ro = new ResizeObserver(() => setCapacity(Math.max(1, Math.floor((el.clientWidth - 76) / 135))))
    ro.observe(el)
    return () => ro.disconnect()
  }, [])
  const visible = tabs.items.slice(0, capacity),
    active = tabs.items.find((t) => t.id === tabs.active)
  if (active && !visible.includes(active)) visible[visible.length - 1] = active
  return (
    <header
      className={'titlebar ' + (mac ? 'mac' : '')}
      onContextMenu={(e) => onContext(e)}
      onMouseDown={(e) => {
        if (desktop && e.button === 0 && !(e.target as HTMLElement).closest('button,[role=tab]')) {
          if (e.detail === 2) void getCurrentWindow().toggleMaximize()
          else void getCurrentWindow().startDragging()
        }
      }}
    >
      <div className="tabstrip" ref={bar} role="tablist">
        {visible.map((tab) => (
          <div
            key={tab.id}
            role="tab"
            tabIndex={0}
            aria-selected={tab.id === tabs.active}
            className={'file-tab ' + (tabs.active === tab.id ? 'active' : '')}
            onClick={() => choose(tab.id)}
            onKeyDown={(e) => {
              if (e.key === 'Enter') choose(tab.id)
            }}
            onAuxClick={(e) => {
              if (e.button === 1) close(tab.id)
            }}
            onContextMenu={(e) => {
              e.stopPropagation()
              onContext(e, tab)
            }}
          >
            {tab.settings ? <Settings2 /> : tab.resultNames ? <Search /> : <EntryIcon path={tabPath(tab)} directory />}
            <span title={tabPath(tab)}>
              {tab.settings
                ? t('Settings', '设置')
                : tab.resultNames
                  ? t('Results', '搜索结果') + ' · ' + basename(tabPath(tab))
                  : basename(tabPath(tab))}
            </span>
            <button
              title={t('Close Tab', '关闭标签页')}
              onClick={(e) => {
                e.stopPropagation()
                close(tab.id)
              }}
            >
              <X />
            </button>
          </div>
        ))}
        <Tool label={t('New Tab', '新建标签页')} onClick={add}>
          <Plus />
        </Tool>
        {tabs.items.length > capacity && (
          <button
            className="icon-button"
            aria-label={t('All Tabs', '所有标签页')}
            onClick={(e) => {
              const b = e.currentTarget.getBoundingClientRect()
              menu({
                x: b.left,
                y: b.bottom,
                items: tabs.items.map((tab) => ({
                  label: tab.settings ? t('Settings', '设置') : basename(tabPath(tab)),
                  run: () => choose(tab.id),
                })),
              })
            }}
          >
            <ChevronDown />
          </button>
        )}
        <div className="agentos-titlebar-drag" data-agentos-window-drag aria-hidden="true" />
      </div>
    </header>
  )
}
const places = {
  Home: House,
  Desktop: Monitor,
  Documents: FileText,
  Downloads: Download,
  Music: Music2,
  Pictures: Image,
  Movies: Film,
}
const zh: Record<string, string> = {
  Home: '个人目录',
  Desktop: '桌面',
  Documents: '文稿',
  Downloads: '下载',
  Music: '音乐',
  Pictures: '图片',
  Movies: '影片',
}
export function Sidebar({
  start,
  prefs,
  cwd,
  set,
  go,
  settings,
  context,
  eject,
  footer,
  drop,
  addFavorite,
}: {
  start: Startup
  prefs: Preferences
  cwd: string
  set: (patch: Partial<Preferences>) => void
  go: (path: string) => void
  settings: () => void
  context: (e: MouseEvent, path: string) => void
  eject: (p: string) => void
  footer: ReactNode
  drop: (paths: string[], dest: string, copy: boolean) => void
  addFavorite: () => void
}) {
  const t = useT()
  function location(path: string, label: string, icon: ReactNode, ejectable = false) {
    return (
      <div
        key={path}
        className={'place-row ' + (cwd === path ? 'current' : '')}
        onContextMenu={(e) => context(e, path)}
        onDragOver={(e) => {
          if (e.dataTransfer.types.includes(dragType)) e.preventDefault()
        }}
        onDrop={(e) => {
          const values = readDrag(e.dataTransfer)
          if (values.length) {
            e.preventDefault()
            drop(values, path, e.altKey || e.ctrlKey)
          }
        }}
      >
        <button title={path} aria-current={cwd === path ? 'location' : undefined} onClick={() => go(path)}>
          {icon}
          <span>{label}</span>
          {prefs.home === path && <Pin className="default-pin" />}
        </button>
        {ejectable && (
          <Tool label={t('Eject', '弹出')} onClick={() => eject(path)}>
            <ArrowUpFromLine />
          </Tool>
        )}
      </div>
    )
  }
  function section(
    label: string,
    collapsed: boolean,
    toggle: () => void,
    children: ReactNode,
    plus?: boolean,
  ) {
    return (
      <section className="sidebar-section">
        <div className="side-heading">
          <button onClick={toggle} aria-expanded={!collapsed}>
            {collapsed ? <ChevronRight /> : <ChevronDown />}
            {label}
          </button>
          {plus && (
            <Tool label={t('Add Current Folder to Favorites', '收藏当前目录')} onClick={addFavorite}>
              <Plus />
            </Tool>
          )}
        </div>
        {!collapsed && children}
      </section>
    )
  }
  return (
    <aside className="sidebar">
      <div className="side-scroll">
        {section(
          t('Locations', '位置'),
          prefs.foldersCollapsed,
          () => set({ foldersCollapsed: !prefs.foldersCollapsed }),
          start.quick.map((place) => {
            const Icon = places[place.name as keyof typeof places] ?? Folder
            return location(place.path, t(place.name, zh[place.name] ?? place.name), <Icon />)
          }),
        )}
        {section(
          t('Favorites', '收藏夹'),
          prefs.favoritesCollapsed,
          () => set({ favoritesCollapsed: !prefs.favoritesCollapsed }),
          prefs.favorites.map((p) => location(p, basename(p), <Folder />)),
          true,
        )}
        {(start.volumes?.length ?? 0) > 0 && (
          <section className="sidebar-section">
            <div className="side-heading static">
              <HardDrive />
              {t('Volumes', '磁盘')}
            </div>
            {start.volumes.map((v) =>
              location(v.path, basename(v.path), <Disc3 />, v.ejectable),
            )}
          </section>
        )}
      </div>
      <div className="sidebar-footer">
        <button onClick={settings}>
          <Settings2 />
          {t('Settings', '设置')}
        </button>
        {footer}
      </div>
    </aside>
  )
}

export function Resizer({
  axis = 'x',
  value,
  min,
  max,
  invert = false,
  onChange,
  label,
}: {
  axis?: 'x' | 'y'
  value: number
  min: number
  max: number
  invert?: boolean
  onChange: (v: number) => void
  label: string
}) {
  const set = (n: number) => onChange(Math.min(max, Math.max(min, n)))
  return (
    <div
      className={'resizer ' + axis}
      role="separator"
      aria-orientation={axis === 'x' ? 'vertical' : 'horizontal'}
      aria-label={label}
      aria-valuenow={Math.round(value)}
      tabIndex={0}
      onKeyDown={(e) => {
        if (['ArrowLeft', 'ArrowUp', 'ArrowRight', 'ArrowDown'].includes(e.key)) {
          e.preventDefault()
          set(value + (e.key === 'ArrowLeft' || e.key === 'ArrowUp' ? -10 : 10) * (invert ? -1 : 1))
        }
      }}
      onPointerDown={(e) => {
        const el = e.currentTarget,
          start = axis === 'x' ? e.clientX : e.clientY
        el.setPointerCapture(e.pointerId)
        const move = (event: PointerEvent) =>
          set(value + ((axis === 'x' ? event.clientX : event.clientY) - start) * (invert ? -1 : 1))
        el.addEventListener('pointermove', move)
        el.addEventListener('lostpointercapture', () => el.removeEventListener('pointermove', move), {
          once: true,
        })
      }}
    />
  )
}
