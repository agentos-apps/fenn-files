import assert from 'node:assert/strict'
import test from 'node:test'
import { AgentOSSDK, ApiError } from 'agentos-sdk-ts'
import { nearbyRecipients, resolveNearbySession } from '../src/lib/nearby.ts'

const bundleId = 'com.litevar.fennFiles'
const receiver = { deviceId: 'remote', name: 'Lin', deviceName: 'Work laptop', deviceType: 'desktop', online: true }
const self = { deviceId: 'local', nearbyTransferEnabled: true }

async function gateway(routes, selfInfo = self) {
  const calls = []
  const sdk = new AgentOSSDK({
    baseUrl: 'https://gateway.invalid',
    fetch: async (url, options) => {
      const path = new URL(url).pathname
      if (path === '/appkit/register') return Response.json({ token: 'fixture', bundleId })
      assert.equal(new Headers(options.headers).get('authorization'), 'Bearer fixture')
      const body = options.body ? JSON.parse(options.body) : undefined
      calls.push({ path, method: options.method, body })
      if (path === '/discoverykit/self') return Response.json(selfInfo)
      assert.ok(Object.hasOwn(routes, path), 'Unexpected Gateway request: ' + path)
      const result = routes[path]
      return result instanceof Response ? result.clone() : Response.json(typeof result === 'function' ? result() : result)
    },
  })
  await sdk.agentos.registerBundle({ bundleId })
  return { sdk, calls }
}

const discover = (sdk) => nearbyRecipients(sdk, new AbortController().signal)

test('device discovery includes devices without Fenn and keeps distinct devices with the same display name', async () => {
  const tablet = { ...receiver, deviceId: 'tablet', deviceName: 'Tablet' }
  const { sdk } = await gateway({
    '/discoverykit/peers': [
      receiver, tablet, receiver, { ...receiver, deviceId: self.deviceId }, { ...receiver, deviceId: 'off', online: false },
    ],
  })
  assert.deepEqual(await discover(sdk), { state: 'ready', peers: [receiver, tablet] })
})

test('empty, old Gateway, and denied device discovery have different outcomes', async () => {
  const empty = await gateway({ '/discoverykit/peers': [] })
  assert.deepEqual(await discover(empty.sdk), { state: 'ready', peers: [] })
  const old = await gateway({ '/discoverykit/peers': new Response(null, { status: 404 }) })
  assert.deepEqual(await discover(old.sdk), { state: 'unsupported' })
  const denied = await gateway({ '/discoverykit/peers': new Response(null, { status: 403 }) })
  await assert.rejects(discover(denied.sdk), (e) => e instanceof ApiError && e.status === 403)
})

test('the old app discovery contract is not used for device delivery', async () => {
  const legacy = await gateway({}, { ...self, registered: false })
  assert.deepEqual(await discover(legacy.sdk), { state: 'unsupported' })
  assert.deepEqual(legacy.calls.map(({ path }) => path), ['/discoverykit/self'])
})

const files = [{ filePath: '/fixture/资料/说明.txt', fileName: '资料/说明.txt', size: 0 }]
const session = { transferId: 'tf-123', targetDeviceId: receiver.deviceId, state: 'preparing', progress: 0, files }

test('device sending uses the SDK send route and preserves relative paths', async () => {
  const route = '/transferkit/send'
  const { sdk, calls } = await gateway({ [route]: session })
  const body = { targetDeviceId: receiver.deviceId, files }
  assert.deepEqual(await sdk.transferkit.send(body), session)
  assert.deepEqual(calls, [{ path: route, method: 'POST', body }])
})

test('placeholder responses only resolve to one new matching session', async () => {
  const prior = { ...session, transferId: 'tf-old' }
  const placeholder = { ...session, transferId: 'tf-pending' }
  const { sdk, calls } = await gateway({ '/transferkit/transfers': [prior, session] })
  assert.deepEqual(await resolveNearbySession(sdk, [prior], placeholder, receiver.deviceId, files), session)
  assert.deepEqual(calls.map(({ path }) => path), ['/transferkit/transfers'])

  const ambiguous = await gateway({ '/transferkit/transfers': [session, { ...session, transferId: 'tf-other' }] })
  assert.equal(await resolveNearbySession(ambiguous.sdk, [prior], placeholder, receiver.deviceId, files), undefined)
})
