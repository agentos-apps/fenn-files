import { useEffect, useRef, useState } from 'react'
import { errorMessage, host, type Entry } from './workspace'

const compare = new Intl.Collator(undefined, { numeric: true, sensitivity: 'base' }).compare
export const byName = (a: Entry, b: Entry) => compare(a[0], b[0]) || (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0)
const cache = new Map<string, Entry[]>()
const empty: Entry[] = []
function save(path: string, rows: Entry[]) {
  cache.delete(path)
  cache.set(path, rows)
  if (cache.size > 12) cache.delete(cache.keys().next().value!)
}
function sortedSnapshot(previous: Entry[], next: Entry[]) {
  if (!previous.length || previous.length !== next.length) return next.sort(byName)
  const incoming = new Map<string, Entry>()
  for (const entry of next) incoming.set(entry[0], entry)
  // A manual refresh commonly finds the same names, already in display order.
  let rows = previous
  for (let i = 0; i < previous.length; i++) {
    const old = previous[i]
    const current = incoming.get(old[0])
    if (!current) return next.sort(byName)
    if (old[1] !== current[1] || old[2] !== current[2] || old[3] !== current[3] || old[4] !== current[4]) {
      if (rows === previous) rows = previous.slice()
      rows[i] = current
    }
  }
  return rows
}
function merge(rows: Entry[], delta: [string, Entry | null][]) {
  const changed = new Set(delta.map(([name]) => name))
  const retained = rows.filter((row) => !changed.has(row[0]))
  const added = delta.flatMap(([, row]) => (row ? [row] : [])).sort(byName)
  if (added.length < 32) {
    for (const row of added) {
      let lo = 0,
        hi = retained.length
      while (lo < hi) {
        const mid = (lo + hi) >>> 1
        if (byName(retained[mid], row) < 0) lo = mid + 1
        else hi = mid
      }
      retained.splice(lo, 0, row)
    }
    return retained
  }
  return retained.concat(added).sort(byName)
}
export function useFolder(path: string) {
  const [state, setState] = useState({ path: '', rows: empty, busy: false, error: '' })
  const refresh = useRef<() => void>(() => {})
  const updateNames = useRef<(names: string[]) => void>(() => {})
  useEffect(() => {
    if (!path) return
    let live = true,
      running = false,
      ready = false,
      full = true
    let rows = cache.get(path) ?? empty
    let timer: ReturnType<typeof setTimeout> | undefined, stop: (() => Promise<void>) | undefined
    const dirty = new Set<string>()
    const publish = (busy: boolean, error = '') => {
      if (live) setState({ path, rows, busy, error })
    }
    async function drain() {
      if (!live || running || !ready) return
      running = true
      try {
        while (live && (full || dirty.size)) {
          const readAll = full || dirty.size > 1024
          const names = Array.from(dirty)
          full = false
          dirty.clear()
          if (readAll) {
            const next = await host.list(path)
            if (!live) return
            rows = sortedSnapshot(rows, next)
          } else {
            const changes = await host.delta(path, names)
            if (!live) return
            rows = merge(rows, changes)
          }
          save(path, rows)
          publish(false)
        }
      } catch (e) {
        publish(false, errorMessage(e))
      } finally {
        running = false
      }
    }
    function schedule(names: string[], rescan = false) {
      for (const n of names) dirty.add(n)
      full ||= rescan
      if (!timer)
        timer = setTimeout(() => {
          timer = undefined
          void drain()
        }, 16)
    }
    refresh.current = () => {
      full = true
      publish(true)
      void drain()
    }
    updateNames.current = (names) => schedule(names)
    publish(true)
    void (async () => {
      try {
        const detach = await host.watch(path, (e) => schedule(e.names, e.rescan))
        if (!live) {
          await detach()
          return
        }
        stop = detach
      } catch {
        /* Browsing remains available when a volume cannot be watched. */
      }
      ready = true
      await drain()
    })()
    return () => {
      live = false
      clearTimeout(timer)
      if (stop) void stop().catch(() => {})
      refresh.current = () => {}
      updateNames.current = () => {}
    }
  }, [path])
  const current =
    state.path === path ? state : { path, rows: cache.get(path) ?? empty, busy: !!path, error: '' }
  return {
    ...current,
    refresh: () => refresh.current(),
    updateNames: (names: string[]) => updateNames.current(names),
  }
}
