import { useEffect, useId, useRef, useState, type KeyboardEvent } from 'react'
import { Check, ChevronUp, FileText, Gift, Image as ImageIcon } from 'lucide-react'
import type { Completions, ModelInfo, ModelSource } from 'agentos-sdk-ts'
import { useT } from './i18n'
import {
  benefitCardName,
  isBenefitCardModel,
  markedBillingType,
  orderPlatformModels,
  planName,
  type MarkedBillingType,
} from './lib/models'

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

const sources: ModelSource[] = ['custom', 'platform', 'local', 'app']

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
  const root = useRef<HTMLDivElement>(null)
  const trigger = useRef<HTMLButtonElement>(null)
  const menu = useRef<HTMLDivElement>(null)
  const menuId = useId()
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

  useEffect(() => {
    if (!open) return
    const current = menu.current
    const target =
      current?.querySelector<HTMLButtonElement>('[aria-checked="true"]') ??
      current?.querySelector<HTMLButtonElement>('[role="menuitemradio"]')
    target?.focus()

    function outside(event: PointerEvent) {
      if (event.target instanceof Node && !root.current?.contains(event.target)) setOpen(false)
    }
    document.addEventListener('pointerdown', outside)
    return () => document.removeEventListener('pointerdown', outside)
  }, [open])

  function dismiss() {
    setOpen(false)
    trigger.current?.focus()
  }

  function navigate(event: KeyboardEvent) {
    if (event.key === 'Escape') {
      event.stopPropagation()
      dismiss()
      return
    }
    if (!['ArrowDown', 'ArrowUp', 'Home', 'End'].includes(event.key)) return
    event.preventDefault()
    const items = [...(menu.current?.querySelectorAll<HTMLButtonElement>('[role="menuitemradio"]') ?? [])]
    if (!items.length) return
    const index = items.indexOf(document.activeElement as HTMLButtonElement)
    const next =
      event.key === 'Home'
        ? 0
        : event.key === 'End'
          ? items.length - 1
          : (index + items.length + (event.key === 'ArrowDown' ? 1 : -1)) % items.length
    items[next]?.focus()
  }

  function option(model?: ModelInfo) {
    const id = model?.id ?? ''
    const optionLabel = model ? model.alias.trim() || model.name : auto
    const image = supportsImageInput(model)
    const modality = image ? t('Supports Images', '支持图片') : t('Text Input', '纯文本输入')
    const checked = id === selectedId
    const card = model && isBenefitCardModel(model)
      ? benefitCardName(model) || t('Benefit Card', '权益卡')
      : undefined
    const billingType = model && markedBillingType(model)
    const billing = billingType && billingLabels[billingType]
    // An in-plan model names its plan after the billing label, as in `Plan (Pro)`.
    const plan = model && billingType === 'in plan' ? planName(model, t) : undefined
    const billingDetail = billing && plan ? t(`${billing} (${plan})`, `${billing}（${plan}）`) : billing
    const app = model?.source === 'app' ? model.appName || model.appBundleId : undefined
    const badge = app || billing
    const details = model
      ? [
          optionLabel,
          model.name !== optionLabel && model.name,
          model.description?.trim(),
          card || app || billingDetail,
          modality,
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
        onClick={() => {
          select(id)
          dismiss()
        }}
      >
        <InputIcon image={image} />
        <span className="agent-model-label">{optionLabel}</span>
        {card ? (
          <span className="agent-model-card" aria-label={`${t('Benefit Card', '权益卡')} · ${card}`}>
            <Gift aria-hidden="true" />
          </span>
        ) : badge && <span className="agent-model-badge">{badge}</span>}
        {checked && <Check className="agent-model-check" aria-hidden="true" />}
      </button>
    )
  }

  return (
    <div
      className="agent-model-picker"
      ref={root}
      onBlur={(event) => {
        if (open && event.relatedTarget instanceof Node && !event.currentTarget.contains(event.relatedTarget))
          setOpen(false)
      }}
    >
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
        onClick={() => setOpen(!open)}
        onKeyDown={(event) => {
          if (!open && (event.key === 'ArrowUp' || event.key === 'ArrowDown')) {
            event.preventDefault()
            setOpen(true)
          }
        }}
      >
        <InputIcon image={supportsImageInput(selected)} />
        <span className="agent-model-label">{label}</span>
        <ChevronUp className="agent-model-chevron" aria-hidden="true" />
      </button>
      {open && (
        <div
          className="popover agent-model-menu"
          ref={menu}
          id={menuId}
          role="menu"
          aria-label={t('Chat Models', '对话模型')}
          onKeyDown={navigate}
        >
          {option()}
          {sources.map((source) => {
            const members = models.filter((model) => model.source === source)
            const group = source === 'platform' ? orderPlatformModels(members) : members
            if (!group.length) return null
            return (
              <div className="agent-model-section" role="group" aria-label={groupLabels[source]} key={source}>
                <div className="agent-model-group" aria-hidden="true">{groupLabels[source]}</div>
                {group.map(option)}
              </div>
            )
          })}
          {!models.length && (
            <div className="agent-model-section agent-model-group" role="status">
              {loading ? t('Loading models…', '正在加载模型…') : t('No models available', '暂无可用模型')}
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
