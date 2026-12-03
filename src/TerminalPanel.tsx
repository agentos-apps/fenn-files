import { lazy, Suspense, useEffect, useImperativeHandle, useRef, useState, type Ref } from 'react'
import { invoke } from '@tauri-apps/api/core'
import { ChevronDown, Plus, TerminalSquare, X } from 'lucide-react'
import { basename } from './workspace'
import { useT } from './i18n'
import { Tool } from './components/Tool'

const Pane = lazy(() => import('./TerminalViewport'))
export const control = (id: string, action: string, extra: object = {}) =>
  invoke<void>('terminal_control', { id, action, ...extra })
export type Session = {
  id: string
  path: string
  ready: Promise<void>
  resolve: () => void
  reject: (e: unknown) => void
}
export interface TerminalHandle {
  open: (path: string) => void
  input: (path: string, input: string) => Promise<void>
}

export function TerminalPanel({
  ref,
  visible,
  cwd,
  show,
  hide,
  quote,
  fail,
}: {
  ref: Ref<TerminalHandle>
  visible: boolean
  cwd: string
  show: () => void
  hide: () => void
  quote: (text: string) => void
  fail: (e: unknown) => void
}) {
  const t = useT(),
    [sessions, setSessions] = useState<Session[]>([]),
    [active, setActive] = useState(''),
    current = useRef<Session | null>(null)
  function add(path: string) {
    let resolve!: () => void, reject!: (e: unknown) => void
    const ready = new Promise<void>((yes, no) => {
      resolve = yes
      reject = no
    })
    void ready.catch(() => {})
    const session = { id: crypto.randomUUID(), path, ready, resolve, reject }
    current.current = session
    setSessions((list) => [...list, session])
    setActive(session.id)
    show()
    return session
  }
  useImperativeHandle(ref, () => ({
    open: add,
    async input(path, input) {
      const s = current.current ?? add(path)
      show()
      await s.ready
      await control(s.id, 'write', { data: input })
    },
  }))
  useEffect(() => {
    if (visible && !current.current && cwd) add(cwd)
  }, [visible, cwd])
  function close(s: Session) {
    const rest = sessions.filter((item) => item !== s)
    setSessions(rest)
    if (s === current.current) {
      current.current = rest[rest.length - 1] ?? null
      setActive(current.current?.id ?? '')
    }
    if (!rest.length) hide()
  }
  return (
    <section className="terminal-panel" hidden={!visible} aria-label={t('Terminal', '终端')}>
      <div className="terminal-bar">
        <TerminalSquare size={15} />
        <strong>{t('Terminal', '终端')}</strong>
        {sessions.map((s, i) => (
          <div key={s.id} className={'terminal-tab ' + (s.id === active ? 'active' : '')}>
            <button
              onClick={() => {
                current.current = s
                setActive(s.id)
              }}
            >
              {i + 1} · {basename(s.path)}
            </button>
            <Tool label={t('Close Terminal', '关闭终端')} onClick={() => close(s)}>
              <X />
            </Tool>
          </div>
        ))}
        <Tool label={t('New Terminal', '新建终端')} onClick={() => add(cwd)}>
          <Plus />
        </Tool>
        <span className="grow" />
        <Tool label={t('Hide Terminal', '收起终端')} onClick={hide}>
          <ChevronDown />
        </Tool>
      </div>
      <Suspense fallback={null}>
        {sessions.map((s) => (
          <Pane key={s.id} session={s} active={visible && active === s.id} fail={fail} quote={quote} />
        ))}
      </Suspense>
    </section>
  )
}
