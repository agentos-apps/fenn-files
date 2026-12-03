import { useCallback, useEffect, useId, useLayoutEffect, useMemo, useRef, useState, type CSSProperties, type KeyboardEvent } from 'react'
import { AppWindow, Check, ChevronLeft, ChevronRight, ChevronUp, Coins, FileText, Gift, Image as ImageIcon } from 'lucide-react'
import type { Completions, ModelInfo, ModelSource } from 'agentos-sdk-ts'
import { useT } from './i18n'
import { markedBillingType, modelMenuEntries, orderPlatformModels, planName, type MarkedBillingType } from './lib/models'

export function supportsImageInput(model: ModelInfo | undefined): boolean {
  return model?.input.includes('image') === true
}

function formatTokens(tokens: number | undefined): string {
  if (tokens === undefined || !Number.isFinite(tokens) || tokens < 0) return '—'
  if (tokens < 1_000) return String(tokens)
  const divisor = tokens < 1_000_000 ? 1_000 : 1_000_000
  const value = tokens / divisor
  return value.toFixed(value >= 100 ? 0 : 1).replace(/\.0$/, '') + (divisor === 1_000 ? 'K' : 'M')
}

function InputIcon({ image }: { image: boolean }) {
  return image ? <ImageIcon aria-hidden="true" /> : <FileText aria-hidden="true" />
}

const sources: ModelSource[] = ['local', 'custom', 'platform', 'app']
const submenuIcons = { 'pay-as-you-go': Coins, 'benefit-card': Gift, app: AppWindow }
const submenuGap = 6
const minMenuWidth = 200

type MenuFocus = 'first' | 'last' | 'selected'

function menuButtons(menu: HTMLElement | null) {
  return Array.from(menu?.querySelectorAll<HTMLButtonElement>('button[role^="menuitem"]') ?? [])
}

function branchButton(menu: HTMLElement | null, id: string) {
  return menuButtons(menu).find((item) => item.dataset.submenu === id)
}

function focusMenu(menu: HTMLElement | null, target: MenuFocus) {
  const items = menuButtons(menu)
  if (target === 'last') items[items.length - 1]?.focus()
  else if (target === 'first') items[0]?.focus()
  else (items.find((item) => item.matches('[aria-checked="true"],[data-selected="true"]')) ?? items[0])?.focus()
}

function moveMenuFocus(event: KeyboardEvent<HTMLDivElement>) {
  if (!['ArrowUp', 'ArrowDown', 'Home', 'End'].includes(event.key)) return
  event.preventDefault()
  const items = menuButtons(event.currentTarget)
  if (!items.length) return
  const index = items.indexOf(document.activeElement as HTMLButtonElement)
  if (event.key === 'Home' || event.key === 'End') {
    items[event.key === 'Home' ? 0 : items.length - 1]?.focus()
    return
  }
  const next = event.key === 'ArrowDown' ? (index + 1) % items.length : index <= 0 ? items.length - 1 : index - 1
  items[next]?.focus()
}

export function AgentModelPicker({
  models,
  selected,
  selectedId,
  loading,
  disabled,
  select,
}: {
  models: ModelInfo[]
  selected: ModelInfo | undefined
  selectedId: string
  loading: boolean
  disabled: boolean
  select: (id: string) => void
}) {
  const t = useT()
  const [open, setOpen] = useState(false)
  const [submenu, setSubmenu] = useState<{ id: string; hover: boolean } | null>(null)
  const [space, setSpace] = useState<{ width: number; height: number }>()
  const root = useRef<HTMLDivElement>(null)
  const trigger = useRef<HTMLButtonElement>(null)
  const popups = useRef<HTMLDivElement>(null)
  const menu = useRef<HTMLDivElement>(null)
  const sideMenu = useRef<HTMLDivElement>(null)
  const openingFocus = useRef<MenuFocus>('selected')
  const previousCompact = useRef<string>(undefined)
  const primaryScroll = useRef(0)
  const hoverTimer = useRef<number>(undefined)
  const menuId = useId()
  const sideMenuId = menuId + '-submenu'

  const sections = useMemo(() => sources.map((source) => {
    const members = models.filter((model) => model.source === source)
    return { source, entries: modelMenuEntries(source === 'platform' ? orderPlatformModels(members) : members, t) }
  }).filter(({ entries }) => entries.length), [models, t])
  const branches = useMemo(
    () => sections.flatMap(({ entries }) => entries.filter((entry) => entry.kind === 'submenu')),
    [sections],
  )
  const width = space?.width ?? 0
  const sideWidth = branches.length && width >= minMenuWidth * 2 + submenuGap
    ? Math.floor((width - submenuGap) / 2)
    : 0
  const branch = branches.find((entry) => entry.id === submenu?.id)
  const side = sideWidth ? branch : undefined
  const compact = !sideWidth && !submenu?.hover ? branch : undefined
  const sideId = side?.id
  const compactId = compact?.id

  const auto = t('Auto', '自动')
  const label = selected
    ? selected.alias.trim() || selected.name
    : selectedId
      ? loading
        ? t('Loading model…', '正在加载模型…')
        : t('Model unavailable', '模型不可用')
      : auto
  const groupLabels: Record<ModelSource, string> = {
    platform: t('Remote · System', '远程 · 系统'),
    custom: t('Remote · Custom', '远程 · 自定义'),
    local: t('Local', '本地'),
    app: t('Apps', '应用'),
  }
  const billingLabels: Record<MarkedBillingType, string> = {
    free: t('Free', '免费'),
    'in plan': t('Plan', '套餐'),
    'pay as you go': t('Pay as You Go', '按量付费'),
  }

  const cancelHover = useCallback(() => {
    window.clearTimeout(hoverTimer.current)
    hoverTimer.current = undefined
  }, [])
  const dismiss = useCallback((restoreFocus = false) => {
    cancelHover()
    setSubmenu(null)
    setOpen(false)
    if (restoreFocus) trigger.current?.focus()
  }, [cancelHover])

  useEffect(() => {
    if (!open) return
    const outside = (event: PointerEvent | FocusEvent) => {
      if (event.target instanceof Node && !root.current?.contains(event.target)) dismiss()
    }
    document.addEventListener('pointerdown', outside)
    document.addEventListener('focusin', outside)
    return () => {
      document.removeEventListener('pointerdown', outside)
      document.removeEventListener('focusin', outside)
      cancelHover()
    }
  }, [open, dismiss, cancelHover])

  useLayoutEffect(() => {
    const overlay = popups.current
    const pane = overlay?.closest('.agent-panel')
    if (!open || !overlay || !pane) return
    const messages = pane.querySelector('.agent-messages') ?? pane
    const measure = () => {
      const rect = overlay.getBoundingClientRect()
      const top = Math.max(0, messages.getBoundingClientRect().top)
      const next = { width: Math.floor(rect.width), height: Math.max(0, Math.floor(rect.bottom - top - 8)) }
      setSpace((previous) => previous?.width === next.width && previous.height === next.height ? previous : next)
    }
    measure()
    const observer = new ResizeObserver(measure)
    observer.observe(messages)
    observer.observe(overlay)
    window.addEventListener('resize', measure)
    return () => {
      observer.disconnect()
      window.removeEventListener('resize', measure)
    }
  }, [open])

  useLayoutEffect(() => {
    if (open) focusMenu(menu.current, openingFocus.current)
  }, [open])

  useLayoutEffect(() => {
    if (sideWidth) return
    cancelHover()
    setSubmenu((current) => current?.hover ? null : current)
  }, [sideWidth, cancelHover])

  useLayoutEffect(() => {
    const previous = previousCompact.current
    previousCompact.current = compactId
    const primary = menu.current
    if (!open || !primary) return
    if (compactId) {
      primary.scrollTop = 0
      focusMenu(primary, 'first')
    } else if (previous) {
      primary.scrollTop = primaryScroll.current
      branchButton(primary, previous)?.focus({ preventScroll: true })
    }
  }, [open, compactId])

  useLayoutEffect(() => {
    const primary = menu.current
    const secondary = sideMenu.current
    const height = space?.height
    const item = sideId && branchButton(primary, sideId)
    if (!primary || !secondary || !item || height === undefined) return
    const position = () => {
      const list = primary.getBoundingClientRect()
      const row = item.getBoundingClientRect()
      if (row.bottom <= list.top || row.top >= list.bottom) {
        if (secondary.contains(document.activeElement)) primary.focus({ preventScroll: true })
        setSubmenu(null)
        return
      }
      const submenuHeight = secondary.getBoundingClientRect().height
      const offset = Math.min(list.bottom - row.top - submenuHeight, height - submenuHeight)
      secondary.style.bottom = Math.max(0, offset) + 'px'
    }
    position()
    const observer = new ResizeObserver(position)
    observer.observe(secondary)
    observer.observe(primary)
    primary.addEventListener('scroll', position)
    return () => {
      primary.removeEventListener('scroll', position)
      observer.disconnect()
    }
  }, [sideId, sideWidth, space?.height])

  function show(target: MenuFocus = 'selected') {
    openingFocus.current = target
    setOpen(true)
  }

  function showSubmenu(id: string) {
    cancelHover()
    primaryScroll.current = menu.current?.scrollTop ?? 0
    setSubmenu({ id, hover: false })
    if (sideWidth) requestAnimationFrame(() => focusMenu(sideMenu.current, 'selected'))
  }

  function hoverSubmenu(id?: string) {
    cancelHover()
    hoverTimer.current = window.setTimeout(() => {
      hoverTimer.current = undefined
      setSubmenu((current) => !id ? null : current?.id === id ? current : { id, hover: true })
    }, 120)
  }

  function returnToList() {
    cancelHover()
    setSubmenu(null)
    if (sideId) branchButton(menu.current, sideId)?.focus({ preventScroll: true })
  }

  function handleMenuKey(event: KeyboardEvent<HTMLDivElement>) {
    const inSubmenu = compactId || sideMenu.current?.contains(event.target as Node)
    if (!open || (event.key !== 'Escape' && !(event.key === 'ArrowLeft' && inSubmenu))) return
    event.preventDefault()
    event.stopPropagation()
    if (compact || side) returnToList()
    else dismiss(true)
  }

  function option(model?: ModelInfo, nested = false) {
    const id = model?.id ?? ''
    const optionLabel = model ? model.alias.trim() || model.name : auto
    const image = supportsImageInput(model)
    const modality = image ? t('Supports Images', '支持图片') : t('Text Input', '纯文本输入')
    const checked = id === selectedId
    const billingType = model && markedBillingType(model)
    const billing = billingType && billingLabels[billingType]
    const plan = model && billingType === 'in plan' ? planName(model, t) : undefined
    const billingDetail = billing && plan ? t(`${billing} (${plan})`, `${billing}（${plan}）`) : billing
    const endpoints = model?.modelEndpoints
    const responses = endpoints?.includes('/v1/responses')
    const showBilling = !nested && billing
    const details = model
      ? [
          optionLabel,
          model.name !== optionLabel && model.name,
          model.description?.trim(),
          billingDetail,
          modality,
          endpoints?.length && t('Endpoints', '接口') + ' · ' + endpoints.join(', '),
          model.contextWindowSize !== undefined &&
            `${t('Context Window', '上下文窗口')} · ${formatTokens(model.contextWindowSize)}`,
        ].filter(Boolean).join('\n')
      : auto
    return (
      <button
        type="button"
        key={id}
        role="menuitemradio"
        tabIndex={-1}
        aria-checked={checked}
        className="agent-model-option"
        title={details}
        onPointerEnter={sideWidth && !nested ? (event) => {
          if (event.pointerType !== 'touch') hoverSubmenu()
        } : undefined}
        onClick={() => {
          select(id)
          dismiss(true)
        }}
      >
        <InputIcon image={image} />
        <span className="agent-model-label">{optionLabel}</span>
        {(responses || showBilling) && (
          <span className="agent-model-badges">
            {responses && <span className="agent-model-badge">Responses</span>}
            {showBilling && <span className="agent-model-badge">{showBilling}</span>}
          </span>
        )}
        {checked && <Check className="agent-model-check" aria-hidden="true" />}
      </button>
    )
  }

  return (
    <div className="agent-model-picker" ref={root} onKeyDown={handleMenuKey}>
      <button
        type="button"
        ref={trigger}
        className="agent-model-trigger"
        disabled={disabled}
        title={label}
        aria-label={`${t('Choose Model', '选择模型')} · ${label}`}
        aria-haspopup="menu"
        aria-expanded={open}
        aria-controls={open ? menuId : undefined}
        onClick={() => open ? dismiss(true) : show()}
        onKeyDown={(event) => {
          if (!open && (event.key === 'ArrowUp' || event.key === 'ArrowDown')) {
            event.preventDefault()
            show(event.key === 'ArrowUp' ? 'last' : 'first')
          }
        }}
      >
        <InputIcon image={supportsImageInput(selected)} />
        <span className="agent-model-label">{label}</span>
        <ChevronUp className="agent-model-chevron" aria-hidden="true" />
      </button>
      {open && (
        <div
          className="agent-model-popups"
          ref={popups}
          style={space && { '--agent-model-menu-height': `${space.height}px` } as CSSProperties}
        >
          <div
            className="popover agent-model-menu"
            ref={menu}
            id={menuId}
            role="menu"
            tabIndex={-1}
            aria-label={compact?.label ?? t('Chat Models', '对话模型')}
            style={sideWidth ? { width: width - sideWidth - submenuGap } : undefined}
            onKeyDown={moveMenuFocus}
          >
            {compact ? (
              <>
                <div className="agent-model-submenu-heading">
                  <button
                    type="button"
                    role="menuitem"
                    tabIndex={-1}
                    className="agent-model-back"
                    aria-label={t('Back to Model List', '返回模型列表')}
                    title={t('Back to Model List', '返回模型列表')}
                    onClick={returnToList}
                  >
                    <ChevronLeft aria-hidden="true" />
                  </button>
                  <span className="agent-model-label" title={compact.label}>{compact.label}</span>
                </div>
                {compact.models.map((model) => option(model, true))}
              </>
            ) : (
              <>
                {option()}
                {sections.map(({ source, entries }) => (
                  <div className="agent-model-section" role="group" aria-label={groupLabels[source]} key={source}>
                    <div className="agent-model-group" aria-hidden="true">{groupLabels[source]}</div>
                    {entries.map((entry) => {
                      if (entry.kind === 'model') return option(entry.model)
                      const Icon = submenuIcons[entry.category]
                      const current = entry.models.find((model) => model.id === selectedId)
                      const expanded = sideId === entry.id
                      return (
                        <button
                          key={entry.id}
                          type="button"
                          role="menuitem"
                          tabIndex={-1}
                          className="agent-model-option"
                          title={entry.title ?? entry.label}
                          aria-haspopup="menu"
                          aria-expanded={expanded}
                          aria-controls={expanded ? sideMenuId : undefined}
                          aria-label={current ? entry.label + ' · ' + (current.alias.trim() || current.name) : entry.label}
                          data-submenu={entry.id}
                          data-selected={!!current}
                          onClick={() => showSubmenu(entry.id)}
                          onPointerEnter={sideWidth ? (event) => {
                            if (event.pointerType !== 'touch') hoverSubmenu(entry.id)
                          } : undefined}
                          onKeyDown={(event) => {
                            if (event.key === 'ArrowRight') {
                              event.preventDefault()
                              showSubmenu(entry.id)
                            }
                          }}
                        >
                          <Icon aria-hidden="true" />
                          <span className="agent-model-label">{entry.label}</span>
                          {current && <Check className="agent-model-check" aria-hidden="true" />}
                          <ChevronRight aria-hidden="true" />
                        </button>
                      )
                    })}
                  </div>
                ))}
                {!models.length && (
                  <div className="agent-model-section agent-model-group" role="status">
                    {loading ? t('Loading models…', '正在加载模型…') : t('No models available', '暂无可用模型')}
                  </div>
                )}
              </>
            )}
          </div>
          {side && (
            <div
              className="popover agent-model-menu agent-model-submenu"
              id={sideMenuId}
              ref={sideMenu}
              role="menu"
              aria-label={side.label}
              style={{ width: sideWidth }}
              onKeyDown={moveMenuFocus}
              onPointerEnter={cancelHover}
            >
              <div className="agent-model-group agent-model-label" title={side.label}>{side.label}</div>
              {side.models.map((model) => option(model, true))}
            </div>
          )}
        </div>
      )}
    </div>
  )
}

export function AgentContextUsage({
  completions,
  capacity,
}: {
  completions?: Completions
  capacity?: number
}) {
  const t = useT()
  const used = completions?.usage?.totalTokens
  const limit = completions?.limits?.contextWindowSize || capacity
  const reportedRatio = completions?.usage?.contextUsageRatio
  const ratio = reportedRatio ?? (typeof used === 'number' && limit && limit > 0 ? used / limit : undefined)
  const percent = ratio !== undefined && Number.isFinite(ratio) && ratio >= 0 ? Math.round(ratio * 100) : '—'
  const label = t('Context Usage', '上下文用量')
  return (
    <span
      className="agent-context-usage"
      aria-label={`${label} ${percent}% · ${formatTokens(used)}/${formatTokens(limit)}`}
      title={`${label} · ${used?.toLocaleString() ?? '—'}/${limit?.toLocaleString() ?? '—'}`}
    >
      {percent}% · {formatTokens(used)}/{formatTokens(limit)}
    </span>
  )
}
