import { useEffect, useRef, useState } from 'react'
import { RefreshCw } from 'lucide-react'
import { useT } from './i18n'
import type { AgentConnection } from './useAgentConnection'

export function AgentStatus({
  connection,
  reconnect,
}: {
  connection: AgentConnection
  reconnect: () => void
}) {
  const t = useT()
  const [open, setOpen] = useState(false)
  const anchor = useRef<HTMLDivElement>(null)
  const trigger = useRef<HTMLButtonElement>(null)
  const action = useRef<HTMLButtonElement>(null)
  const labels = {
    connected: t('Connected', '已连接'),
    connecting: t('Connecting', '正在连接'),
    disconnected: t('Disconnected', '已断开'),
  }
  const label = `AgentOS ${labels[connection.status]}`
  const error = connection.status === 'disconnected' ? connection.error : undefined

  function close() {
    setOpen(false)
    trigger.current?.focus({ preventScroll: true })
  }

  useEffect(() => {
    if (!open) return
    action.current?.focus({ preventScroll: true })
    function dismiss(event: PointerEvent) {
      if (event.target instanceof Node && !anchor.current?.contains(event.target)) setOpen(false)
    }
    document.addEventListener('pointerdown', dismiss)
    return () => document.removeEventListener('pointerdown', dismiss)
  }, [open])

  return (
    <div
      className="agent-connection"
      ref={anchor}
      onKeyDown={(event) => {
        if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
          event.preventDefault()
          setOpen(true)
        } else if (open && (event.key === 'Escape' || event.key === 'Tab')) {
          close()
        } else if (!open && event.key !== 'Enter' && event.key !== ' ') {
          return
        }
        // Keep file shortcuts from handling keys intended for the connection menu.
        event.stopPropagation()
      }}
    >
      <button
        ref={trigger}
        type="button"
        className="icon-button agent-connection-trigger"
        aria-haspopup="menu"
        aria-expanded={open}
        aria-controls={open ? 'agent-connection-options' : undefined}
        aria-label={label}
        title={label}
        onClick={() => (open ? close() : setOpen(true))}
      >
        <span className="agent-connection-light" data-status={connection.status} />
      </button>
      {open && (
        <div
          id="agent-connection-options"
          className="popover agent-connection-popover"
          role="menu"
          aria-labelledby="agent-connection-label"
          aria-describedby={error ? 'agent-connection-error' : undefined}
        >
          <div id="agent-connection-label" className="agent-connection-label">{label}</div>
          {error && (
            <p id="agent-connection-error" className="agent-connection-error" title={error}>
              {error}
            </p>
          )}
          <button
            ref={action}
            type="button"
            role="menuitem"
            className="workspace-option"
            onClick={() => {
              close()
              reconnect()
            }}
          >
            <RefreshCw />
            {connection.status === 'disconnected'
              ? t('Connect to AgentOS', '手动连接 AgentOS')
              : t('Reconnect to AgentOS', '重新连接 AgentOS')}
          </button>
        </div>
      )}
    </div>
  )
}
