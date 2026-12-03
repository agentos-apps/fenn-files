import type { ModelBillingType, ModelInfo } from 'agentos-sdk-ts'

/** The billing types the model menu marks with a badge; a benefit card model is shown with its card instead. */
export type MarkedBillingType = Exclude<ModelBillingType, 'benefit card'>

/** Picks the English or the Chinese text, like the translator of the UI. */
type Translate = (english: string, chinese: string) => string

function clean(value: string | undefined): string | undefined {
  const trimmed = value?.trim()
  return trimmed || undefined
}

/** Whether a benefit card serves the model, told by its billing type; such a model keeps the platform source. */
export function isBenefitCardModel(model: ModelInfo): boolean {
  return model.source === 'platform' && model.billingType === 'benefit card'
}

/**
 * The billing type the model menu marks next to a model, or undefined when it marks none.
 *
 * Only system (platform) models that are not benefit card models are marked; a model whose billing type is
 * unknown is not marked.
 */
export function markedBillingType(model: ModelInfo): MarkedBillingType | undefined {
  if (model.source !== 'platform' || model.billingType === 'benefit card') return undefined
  return model.billingType
}

/** The name of the benefit card that serves the model, which identifies the card; undefined for other models. */
export function benefitCardName(model: ModelInfo): string | undefined {
  return isBenefitCardModel(model) ? clean(model.cardName) : undefined
}

/**
 * The name of the plan that serves the model, in the language `t` picks, falling back to the other language.
 * Undefined when the server sent no (or only a blank) plan name.
 */
export function planName(model: ModelInfo, t: Translate): string | undefined {
  const english = clean(model.planNameEn)
  const chinese = clean(model.planNameZh)
  return clean(t(english ?? chinese ?? '', chinese ?? english ?? ''))
}

/** Position of a general system model's billing type in the default order; benefit card models come after it. */
function billingRank(type: ModelBillingType | undefined): number {
  switch (type) {
    case 'free':
      return 0
    case 'in plan':
      return 1
    case 'pay as you go':
      return 2
    default:
      return 3
  }
}

/**
 * Orders the models of the system (platform) group: the general models first, by billing type (free, in plan,
 * pay as you go, then the ones whose billing type is unknown), then the benefit card models, with the models of
 * one card next to each other and the cards sorted by name (a card without a name goes last).
 *
 * Models of one billing type or one card keep their relative order; the input is not modified.
 */
export function orderPlatformModels(models: readonly ModelInfo[]): ModelInfo[] {
  const general = models
    .filter((model) => !isBenefitCardModel(model))
    .map((model, index) => ({ model, index }))
    .sort((a, b) => billingRank(a.model.billingType) - billingRank(b.model.billingType) || a.index - b.index)
    .map((entry) => entry.model)

  const cards = new Map<string, ModelInfo[]>()
  for (const model of models.filter(isBenefitCardModel)) {
    const key = benefitCardName(model) ?? ''
    cards.set(key, [...(cards.get(key) ?? []), model])
  }
  const clustered = [...cards.entries()]
    .sort(([a], [b]) => {
      if (!a || !b) return a ? -1 : b ? 1 : 0
      const x = a.toLowerCase()
      const y = b.toLowerCase()
      return x < y ? -1 : x > y ? 1 : a < b ? -1 : a > b ? 1 : 0
    })
    .flatMap(([, members]) => members)
  return [...general, ...clustered]
}

type Submenu = {
  id: string
  category: 'pay-as-you-go' | 'benefit-card' | 'app'
  label: string
  title?: string
}

export type ModelMenuEntry =
  | { kind: 'model'; model: ModelInfo }
  | (Submenu & { kind: 'submenu'; models: ModelInfo[] })

function submenuFor(model: ModelInfo, t: Translate): Submenu | undefined {
  if (isBenefitCardModel(model)) {
    const name = benefitCardName(model)
    const billing = t('Benefit Card Pay as You Go', '权益卡按量付费')
    return {
      id: `card:${name ?? ''}`,
      category: 'benefit-card',
      label: name ?? billing,
      title: name && `${name} · ${billing}`,
    }
  }
  if (model.source === 'platform' && model.billingType === 'pay as you go') {
    return { id: 'pay-as-you-go', category: 'pay-as-you-go', label: t('Pay as You Go', '按量付费') }
  }
  if (model.source === 'app') {
    const bundle = clean(model.appBundleId)
    const name = clean(model.appName)
    return {
      id: bundle ? `app:bundle:${bundle}` : `app:name:${name ?? ''}`,
      category: 'app',
      label: name ?? bundle ?? t('App Models', '应用模型'),
      title: bundle,
    }
  }
}

export function modelMenuEntries(models: readonly ModelInfo[], t: Translate): ModelMenuEntry[] {
  const entries: ModelMenuEntry[] = []
  const groups = new Map<string, Extract<ModelMenuEntry, { kind: 'submenu' }>>()
  for (const model of models) {
    const submenu = submenuFor(model, t)
    if (!submenu) {
      entries.push({ kind: 'model', model })
      continue
    }
    const existing = groups.get(submenu.id)
    if (existing) existing.models.push(model)
    else {
      const group = { ...submenu, kind: 'submenu' as const, models: [model] }
      groups.set(submenu.id, group)
      entries.push(group)
    }
  }
  return entries
}
