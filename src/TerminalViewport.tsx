import { useEffect, useLayoutEffect, useRef, useState } from 'react'
import { Channel, invoke } from '@tauri-apps/api/core'
import { readText, writeText } from '@tauri-apps/plugin-clipboard-manager'
import { Terminal as Xterm } from '@xterm/xterm'
import { FitAddon } from '@xterm/addon-fit'
import '@xterm/xterm/css/xterm.css'
import { ClipboardPaste, Copy, MessageSquareQuote } from 'lucide-react'
import { errorMessage } from './workspace'
import { useT } from './i18n'
import { control, type Session } from './TerminalPanel'

export default function TerminalViewport({
  session,
  active,
  fail,
  quote,
}: {
  session: Session
  active: boolean
  fail: (e: unknown) => void
  quote: (text: string) => void
}) {
  const t = useT(),
    container = useRef<HTMLDivElement>(null),
    term = useRef<Xterm | null>(null),
    fit = useRef<FitAddon | null>(null)
  const [menu, setMenu] = useState<{ x: number; y: number } | null>(null)
  const callbacks = useRef({ fail, quote })
  callbacks.current = { fail, quote }
  useEffect(() => {
    if (!container.current) return
    let live = true
    const x = new Xterm({
      fontFamily: 'ui-monospace, SFMono-Regular, Menlo, Consolas, monospace',
      fontSize: 12.5,
      cursorBlink: true,
      scrollback: 6000,
      theme: {
        background: '#18212c',
        foreground: '#e3eaf2',
        cursor: '#a7d1fd',
        selectionBackground: '#455d78',
      },
    })
    const f = new FitAddon()
    x.loadAddon(f)
    term.current = x
    fit.current = f
    x.open(container.current)
    f.fit()
    const output = new Channel<number[] | null>()
    output.onmessage = (bytes) => {
      if (live) {
        if (bytes === null) x.writeln('\r\n[Process exited]')
        else x.write(new Uint8Array(bytes))
      }
    }
    const started = invoke<void>('terminal_start', {
      id: session.id,
      path: session.path,
      cols: x.cols,
      rows: x.rows,
      output,
    })
    void started
      .then(() => {
        if (live) {
          session.resolve()
          f.fit()
        } else void control(session.id, 'close')
      })
      .catch((e) => {
        session.reject(e)
        if (live) x.writeln(errorMessage(e))
      })
    x.onData((data) => {
      void session.ready.then(() => control(session.id, 'write', { data })).catch(callbacks.current.fail)
    })
    x.onResize(({ cols, rows }) => {
      void session.ready
        .then(() => {
          if (live) return control(session.id, 'resize', { cols, rows })
        })
        .catch(() => {})
    })
    const resize = new ResizeObserver(() => {
      if (container.current?.offsetWidth) f.fit()
    })
    resize.observe(container.current)
    return () => {
      live = false
      resize.disconnect()
      x.dispose()
      term.current = null
      void started.then(() => control(session.id, 'close')).catch(() => {})
    }
  }, [session])
  useLayoutEffect(() => {
    if (active) {
      fit.current?.fit()
      term.current?.focus()
    }
  }, [active])
  useEffect(() => {
    if (!menu) return
    const close = () => setMenu(null)
    document.addEventListener('pointerdown', close)
    return () => document.removeEventListener('pointerdown', close)
  }, [menu])
  return (
    <div
      className="terminal-screen"
      hidden={!active}
      onContextMenu={(e) => {
        e.preventDefault()
        setMenu({ x: Math.min(e.clientX, innerWidth - 175), y: Math.min(e.clientY, innerHeight - 112) })
      }}
    >
      <div ref={container} className="terminal-surface" />
      {menu && (
        <div
          className="popup-menu"
          style={{ left: menu.x, top: menu.y }}
          onPointerDown={(e) => e.stopPropagation()}
        >
          <button
            disabled={!term.current?.hasSelection()}
            onClick={() => {
              void writeText(term.current?.getSelection() ?? '').catch(fail)
              setMenu(null)
            }}
          >
            <Copy />
            {t('Copy', '复制')}
          </button>
          <button
            onClick={() => {
              void readText()
                .then((text) => term.current?.paste(text))
                .catch(fail)
              setMenu(null)
            }}
          >
            <ClipboardPaste />
            {t('Paste', '粘贴')}
          </button>
          <button
            disabled={!term.current?.hasSelection()}
            onClick={() => {
              quote(term.current?.getSelection() ?? '')
              setMenu(null)
            }}
          >
            <MessageSquareQuote />
            {t('Send to Agent', '发送给助手')}
          </button>
        </div>
      )}
    </div>
  )
}
