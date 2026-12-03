import assert from 'node:assert/strict'
import test from 'node:test'
import {
  benefitCardName,
  isBenefitCardModel,
  markedBillingType,
  modelMenuEntries,
  orderPlatformModels,
  planName,
} from '../src/lib/models.ts'

function model(id, extra = {}) {
  return { id, name: id, alias: '', source: 'platform', input: ['text'], ...extra }
}

function card(id, cardName) {
  return model(id, { billingType: 'benefit card', cardName })
}

const ids = (models) => models.map((item) => item.id)
const english = (en) => en
const chinese = (_en, zh) => zh

test('a benefit card model is a platform model whose billing type is benefit card', () => {
  assert.equal(isBenefitCardModel(card('a', 'Spring')), true)
  assert.equal(isBenefitCardModel(card('b', undefined)), true)
  assert.equal(isBenefitCardModel(model('c', { billingType: 'in plan' })), false)
  assert.equal(isBenefitCardModel(model('d', { source: 'custom', billingType: 'benefit card', cardName: 'Spring' })), false)
})

test('the benefit card is identified by its trimmed name only', () => {
  assert.equal(benefitCardName(card('a', ' Spring card ')), 'Spring card')
  assert.equal(benefitCardName(card('b', '  ')), undefined)
  assert.equal(benefitCardName(model('c', { cardName: 'Spring card' })), undefined)
})

test('only system models that are not benefit card models get a billing badge', () => {
  assert.equal(markedBillingType(model('a', { billingType: 'free' })), 'free')
  assert.equal(markedBillingType(model('b', { billingType: 'in plan' })), 'in plan')
  assert.equal(markedBillingType(model('c', { billingType: 'pay as you go' })), 'pay as you go')
  assert.equal(markedBillingType(model('d')), undefined)
  assert.equal(markedBillingType(card('e', 'Spring')), undefined)
  assert.equal(markedBillingType(model('f', { source: 'local', billingType: 'free' })), undefined)
})

test('the plan name follows the language and falls back to the other one', () => {
  const both = model('a', { billingType: 'in plan', planNameEn: 'Pro', planNameZh: '专业版' })
  assert.equal(planName(both, english), 'Pro')
  assert.equal(planName(both, chinese), '专业版')

  assert.equal(planName(model('b', { planNameZh: ' 专业版 ' }), english), '专业版')
  assert.equal(planName(model('c', { planNameEn: 'Pro' }), chinese), 'Pro')

  assert.equal(planName(model('d', { planNameEn: '  ', planNameZh: '' }), english), undefined)
  assert.equal(planName(model('e'), chinese), undefined)
})

test('general system models are ordered by billing type, unknown last, keeping the input order within a type', () => {
  const input = [
    model('unknown-1'),
    model('payg', { billingType: 'pay as you go' }),
    model('plan-1', { billingType: 'in plan' }),
    model('free-1', { billingType: 'free' }),
    model('unknown-2'),
    model('plan-2', { billingType: 'in plan' }),
    model('free-2', { billingType: 'free' }),
  ]
  assert.deepEqual(ids(orderPlatformModels(input)), ['free-1', 'free-2', 'plan-1', 'plan-2', 'payg', 'unknown-1', 'unknown-2'])
})

test('benefit card models come last, one card after the other, with the cards sorted by name', () => {
  const input = [
    card('b1', 'beta card'),
    model('payg', { billingType: 'pay as you go' }),
    card('a1', 'Alpha card'),
    card('none-1', undefined),
    card('b2', 'beta card'),
    model('free', { billingType: 'free' }),
    card('a2', 'Alpha card'),
    card('none-2', ' '),
  ]
  assert.deepEqual(ids(orderPlatformModels(input)), ['free', 'payg', 'a1', 'a2', 'b1', 'b2', 'none-1', 'none-2'])
})

test('ordering does not modify the input and keeps a list that is already ordered', () => {
  const input = [model('free', { billingType: 'free' }), model('plan', { billingType: 'in plan' }), card('c', 'Spring')]
  const snapshot = [...input]
  assert.deepEqual(ids(orderPlatformModels(input)), ['free', 'plan', 'c'])
  assert.deepEqual(input, snapshot)
  assert.deepEqual(orderPlatformModels([]), [])
})

test('the model menu groups billing entries even when they share the same name and endpoints', () => {
  const sharedModel = { name: 'shared', alias: 'Shared', modelEndpoints: ['/v1/chat/completions'] }
  const models = [
    model('spring-a', { ...sharedModel, billingType: 'benefit card', cardName: ' Spring ' }),
    model('paid-a', { ...sharedModel, billingType: 'pay as you go' }),
    model('free', { name: 'shared', billingType: 'free' }),
    model('plan', { billingType: 'in plan' }),
    card('summer', 'Summer'),
    model('paid-b', { billingType: 'pay as you go' }),
    card('spring-b', 'Spring'),
    card('unnamed', ' '),
  ]
  const entries = modelMenuEntries(orderPlatformModels(models), english)
  assert.deepEqual(entries.filter((entry) => entry.kind === 'model').map((entry) => entry.model.id), ['free', 'plan'])
  assert.deepEqual(entries.filter((entry) => entry.kind === 'submenu').map(({ label, models }) => [label, ids(models)]), [
    ['Pay as You Go', ['paid-a', 'paid-b']],
    ['Spring', ['spring-a', 'spring-b']],
    ['Summer', ['summer']],
    ['Benefit Card Pay as You Go', ['unnamed']],
  ])
})

test('application submenus use each bundle while custom and local models remain individually selectable', () => {
  const app = (id, bundle) => model(id, { source: 'app', appName: 'Editor', appBundleId: bundle })
  const entries = modelMenuEntries([
    app('one', 'dev.a'),
    model('custom', { source: 'custom', billingType: 'pay as you go' }),
    app('two', 'dev.b'),
    app('three', 'dev.a'),
    model('local', { source: 'local' }),
    model('unnamed', { source: 'app', appBundleId: 'dev.c' }),
  ], english)
  assert.deepEqual(entries.filter((entry) => entry.kind === 'model').map((entry) => entry.model.id), ['custom', 'local'])
  assert.deepEqual(entries.filter((entry) => entry.kind === 'submenu').map(({ label, title, models }) => [label, title, ids(models)]), [
    ['Editor', 'dev.a', ['one', 'three']],
    ['Editor', 'dev.b', ['two']],
    ['dev.c', 'dev.c', ['unnamed']],
  ])
})
