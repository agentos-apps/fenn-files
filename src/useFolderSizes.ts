import { useEffect, useRef, useState } from 'react'
import { host, isRegularDirectory, type Change, type Entry } from './workspace'

const empty: ReadonlyMap<string, number | null> = new Map()

export function useFolderSizes(path: string, rows: Entry[], revision: number) {
  const [state, setState] = useState<{ path: string; revision: number; sizes: typeof empty } | null>(null)
  const updateRows = useRef<((rows: Entry[]) => void) | null>(null)

  useEffect(() => {
    setState(null)
    if (!path) return
    const controller = new AbortController(), { signal } = controller
    const sizes = new Map<string, number | null>(), pending = new Set<string>()
    let folders = new Map<string, Entry>()
    let ready = false, running = false
    let timer: ReturnType<typeof setTimeout> | undefined, frame: number | undefined
    let stop: (() => Promise<void>) | undefined

    function publish() {
      frame ??= requestAnimationFrame(() => {
        frame = undefined
        setState({ path, revision, sizes: new Map(sizes) })
      })
    }
    function schedule() {
      if (signal.aborted || !ready || running || !pending.size || timer !== undefined) return
      timer = setTimeout(() => {
        timer = undefined
        void scan()
      }, 100)
    }
    async function scan() {
      if (!pending.size || signal.aborted) return
      running = true
      const batch = Array.from(pending), remaining = new Set(batch)
      pending.clear()
      function receive(name: string, size: number | null) {
        remaining.delete(name)
        if (signal.aborted || !folders.has(name) || pending.has(name) || sizes.get(name) === size) return
        sizes.set(name, size)
        publish()
      }
      try {
        await host.measureFolders(path, batch, signal, (results) => {
          for (const [name, size] of results) receive(name, size)
        })
      } catch {
        // Workers may lose access to a volume while a batch is running.
        for (const name of remaining) receive(name, null)
      } finally {
        running = false
        if (!signal.aborted) schedule()
      }
    }
    function invalidate(change: Change) {
      if (signal.aborted) return
      for (const name of change.rescan ? folders.keys() : change.names) {
        if (folders.has(name)) pending.add(name)
      }
      schedule()
    }
    const refreshOnFocus = () => invalidate({ names: [], rescan: true })

    updateRows.current = (rows) => {
      const next = new Map<string, Entry>()
      for (const row of rows) {
        if (!isRegularDirectory(row)) continue
        const name = row[0], previous = folders.get(name)
        next.set(name, row)
        if (previous !== row) pending.add(name)
        if (previous?.[3] !== row[3] && sizes.delete(name)) publish()
      }
      for (const name of folders.keys()) {
        if (next.has(name)) continue
        pending.delete(name)
        if (sizes.delete(name)) publish()
      }
      folders = next
      schedule()
    }

    void (async () => {
      try {
        const detach = await host.watch(path, invalidate, true)
        if (signal.aborted) {
          await detach()
          return
        }
        stop = detach
      } catch {
        if (!signal.aborted) window.addEventListener('focus', refreshOnFocus)
      }
      ready = true
      schedule()
    })()

    return () => {
      controller.abort()
      clearTimeout(timer)
      if (frame !== undefined) cancelAnimationFrame(frame)
      window.removeEventListener('focus', refreshOnFocus)
      if (stop) void stop().catch(() => {})
      updateRows.current = null
    }
  }, [path, revision])

  useEffect(() => updateRows.current?.(rows), [path, revision, rows])
  return state?.path === path && state.revision === revision ? state.sizes : empty
}
