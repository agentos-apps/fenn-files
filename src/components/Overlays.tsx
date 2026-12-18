import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from 'react'
import { Check, X } from 'lucide-react'
import { useT } from '../i18n'
export interface MenuItem {
  label: string
  run?: () => void
  icon?: ReactNode
  shortcut?: string
  disabled?: boolean
  checked?: boolean
  checkType?: 'checkbox'
  danger?: boolean
  line?: boolean
}
export type Menu = { items: MenuItem[] } & (
  | { x: number; y: number }
  | { anchor: HTMLButtonElement; id: string; label: string }
)
export interface Prompt {
  title: string
  description?: string
  initial?: string
  confirm: string
  danger?: boolean
  submit: (value: string) => void
}
export function Popup({ menu, close }: { menu: Menu; close: () => void }) {
  const root = useRef<HTMLDivElement>(null)
  const anchored = 'anchor' in menu ? menu : null
  useLayoutEffect(() => {
    const el = root.current!
    const edge = 5
    const gap = 4
    const left = (x: number) => Math.max(edge, Math.min(x, innerWidth - el.offsetWidth - edge))
    if (!('anchor' in menu)) {
      el.style.minWidth = ''
      el.style.maxHeight = ''
      el.style.left = left(menu.x) + 'px'
      el.style.top = Math.max(edge, Math.min(menu.y, innerHeight - el.offsetHeight - edge)) + 'px'
      el.focus()
      return
    }
    const anchor = menu.anchor
    function position() {
      const rect = anchor.getBoundingClientRect()
      el.style.minWidth = rect.width + 'px'
      const below = innerHeight - rect.bottom - gap - edge
      const above = rect.top - gap - edge
      const height = el.scrollHeight + el.offsetHeight - el.clientHeight
      const opensUp = height > below && above > below
      el.style.maxHeight = Math.max(0, opensUp ? above : below) + 'px'
      el.style.left = left(rect.right - el.offsetWidth) + 'px'
      el.style.top = (opensUp ? rect.top - gap - el.offsetHeight : rect.bottom + gap) + 'px'
    }
    position()
    const selection = el.querySelector<HTMLButtonElement>('[aria-checked="true"]') ?? el
    selection.focus({ preventScroll: true })
    window.addEventListener('resize', position)
    window.addEventListener('scroll', position, true)
    return () => {
      window.removeEventListener('resize', position)
      window.removeEventListener('scroll', position, true)
    }
  }, [menu])
  useEffect(() => {
    const dismiss = (e: PointerEvent) => {
      const target = e.target as Node
      if (!root.current?.contains(target) && !anchored?.anchor.contains(target)) close()
    }
    window.addEventListener('pointerdown', dismiss, true)
    return () => window.removeEventListener('pointerdown', dismiss, true)
  }, [anchored, close])
  function finish() {
    close()
    anchored?.anchor.focus({ preventScroll: true })
  }
  return (
    <div
      role="menu"
      id={anchored?.id}
      aria-label={anchored?.label}
      ref={root}
      tabIndex={-1}
      className="popup-menu"
      onContextMenu={(e) => e.preventDefault()}
      onKeyDown={(e) => {
        if (e.key === 'Escape' || (anchored && e.key === 'Tab')) {
          if (e.key === 'Escape') e.preventDefault()
          finish()
          return
        }
        const buttons = Array.from(e.currentTarget.querySelectorAll<HTMLButtonElement>('button:enabled'))
        const index = buttons.indexOf(document.activeElement as HTMLButtonElement)
        if (['ArrowDown', 'ArrowUp', 'Home', 'End'].includes(e.key)) {
          e.preventDefault()
          if (e.key === 'Home') buttons[0]?.focus()
          else if (e.key === 'End') buttons[buttons.length - 1]?.focus()
          else if (e.key === 'ArrowDown') buttons[(index + 1) % buttons.length]?.focus()
          else buttons[index > 0 ? index - 1 : buttons.length - 1]?.focus()
        } else if (anchored && e.key.trim().length === 1 && !e.metaKey && !e.ctrlKey && !e.altKey) {
          const initial = e.key.toLocaleLowerCase()
          buttons.find((b) => b.textContent?.trim().toLocaleLowerCase().startsWith(initial))?.focus()
        }
      }}
    >
      {menu.items.map((item, i) => (
        <div key={i}>
          {item.line && <hr />}
          <button
            role={item.checked === undefined ? 'menuitem' : item.checkType ? 'menuitemcheckbox' : 'menuitemradio'}
            aria-checked={item.checked}
            tabIndex={anchored ? -1 : undefined}
            disabled={item.disabled}
            className={item.danger ? 'danger' : ''}
            onClick={() => {
              finish()
              item.run?.()
            }}
          >
            {item.icon}
            <span>{item.label}</span>
            {item.checked && <Check className="menu-check" aria-hidden="true" />}
            {item.shortcut && <kbd>{item.shortcut}</kbd>}
          </button>
        </div>
      ))}
    </div>
  )
}
export function Modal({ prompt, close }: { prompt: Prompt; close: () => void }) {
  const t = useT(),
    [value, setValue] = useState(prompt.initial ?? ''),
    input = useRef<HTMLInputElement>(null)
  useEffect(() => {
    const el = input.current
    if (el) {
      el.focus()
      const dot = value.lastIndexOf('.')
      el.setSelectionRange(0, dot > 0 ? dot : value.length)
    }
  }, [])
  return (
    <div
      className="modal-veil"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget) close()
      }}
    >
      <form
        className="dialog"
        role="dialog"
        aria-modal="true"
        aria-labelledby="dialog-title"
        onKeyDown={(e) => {
          if (e.key === 'Escape') close()
        }}
        onSubmit={(e) => {
          e.preventDefault()
          if (prompt.initial !== undefined && !value.trim()) return
          close()
          prompt.submit(value.trim())
        }}
      >
        <div className="dialog-heading">
          <h2 id="dialog-title">{prompt.title}</h2>
          <button type="button" className="icon-button" aria-label={t('Close', '关闭')} onClick={close}>
            <X />
          </button>
        </div>
        {prompt.description && <p>{prompt.description}</p>}
        {prompt.initial !== undefined && (
          <input
            aria-label={prompt.title}
            ref={input}
            value={value}
            onChange={(e) => setValue(e.target.value)}
          />
        )}
        <div className="dialog-actions">
          <button
            type="button"
            className="secondary"
            autoFocus={prompt.initial === undefined}
            onClick={close}
          >
            {t('Cancel', '取消')}
          </button>
          <button
            className={prompt.danger ? 'danger-button' : 'primary'}
            disabled={prompt.initial !== undefined && !value.trim()}
          >
            {prompt.confirm}
          </button>
        </div>
      </form>
    </div>
  )
}
