import { useEffect, useState } from 'react'
import { ApiError } from 'agentos-sdk-ts'
import { CircleAlert, Laptop, LoaderCircle, Monitor, Radio, Smartphone, Tablet, WifiOff } from 'lucide-react'
import { useT } from './i18n'
import { nearbyRecipients, type NearbyDevice, type NearbySnapshot } from './lib/nearby'
import type { AgentConnection } from './useAgentConnection'
import { errorMessage } from './workspace'

type Discovery =
  | NearbySnapshot
  | { state: 'loading' }
  | { state: 'denied' }
  | { state: 'error'; message: string }

const deviceIcons = new Map([
  ['desktop', Monitor],
  ['tablet', Tablet],
  ['mobile', Smartphone],
  ['phone', Smartphone],
  ['smartphone', Smartphone],
])

function Recipient({
  peer,
  disabled,
  sending,
  choose,
}: {
  peer: NearbyDevice
  disabled: boolean
  sending: boolean
  choose: (peer: NearbyDevice) => void
}) {
  const t = useT()
  const name = peer.name || peer.deviceName || t('Nearby Device', '附近设备')
  const initial = Array.from(peer.name?.trim() || '')[0]?.toLocaleUpperCase()
  const type = (peer.deviceType || '').toLowerCase()
  const Device = deviceIcons.get(type) ?? Laptop
  const deviceName = peer.deviceName !== name ? peer.deviceName : ''
  return (
    <button
      type="button"
      className="nearby-peer"
      disabled={disabled}
      onClick={() => choose(peer)}
      title={deviceName ? name + ' · ' + deviceName : name}
    >
      <span className="nearby-avatar" aria-hidden="true">
        {sending ? <LoaderCircle className="spin" /> : initial || <Device />}
        {initial && !sending && (
          <span className="nearby-device-glyph">
            <Device />
          </span>
        )}
      </span>
      <strong>{name}</strong>
      {deviceName && <small>{deviceName}</small>}
    </button>
  )
}

export function NearbyDiscovery({
  connection,
  ready,
  sendingTo,
  choose,
}: {
  connection: AgentConnection
  ready: boolean
  sendingTo: string | null
  choose: (peer: NearbyDevice) => void
}) {
  const t = useT()
  const sdk = connection.status === 'connected' ? connection.sdk : null
  const [discovery, setDiscovery] = useState<Discovery>({ state: 'loading' })
  useEffect(() => {
    setDiscovery({ state: 'loading' })
    if (!sdk) return
    const client = sdk
    const abort = new AbortController()
    let timer: ReturnType<typeof setTimeout>
    async function refresh() {
      let delay = 2500
      try {
        const snapshot = await nearbyRecipients(client, abort.signal)
        if (abort.signal.aborted) return
        setDiscovery(snapshot)
        if (snapshot.state === 'unsupported') delay = 15000
      } catch (error) {
        if (abort.signal.aborted) return
        if (error instanceof ApiError && error.status === 403) {
          setDiscovery({ state: 'denied' })
          return
        }
        setDiscovery({ state: 'error', message: errorMessage(error) })
      }
      timer = setTimeout(() => void refresh(), delay)
    }
    void refresh()
    return () => {
      abort.abort()
      clearTimeout(timer)
    }
  }, [sdk])

  const peers = sdk && discovery.state === 'ready' ? discovery.peers : []
  if (peers.length)
    return (
      <section className="nearby-recipients">
        <div className="nearby-recipients-heading" role="status" aria-atomic="true">
          <strong>
            {sendingTo
              ? t('Requesting transfer…', '正在发起传输…')
              : t(`Nearby Devices (${peers.length})`, `附近设备（${peers.length}）`)}
          </strong>
          {!sendingTo && (
            <span className="nearby-listening">
              <Radio aria-hidden="true" />
              {t('Still searching…', '仍在查找…')}
            </span>
          )}
        </div>
        {!sendingTo && (
          <p className="nearby-note">
            {t('Click a device to send via AgentOS.', '点击设备即可通过 AgentOS 发送。')}
          </p>
        )}
        <div className="nearby-peer-grid">
          {peers.map((peer) => (
            <Recipient
              key={peer.deviceId}
              peer={peer}
              disabled={!ready || !!sendingTo}
              sending={sendingTo === peer.deviceId}
              choose={choose}
            />
          ))}
        </div>
      </section>
    )

  let title = t('Looking for nearby devices…', '正在查找附近设备…')
  let detail = ''
  let Icon = Radio
  let active = true
  if (sendingTo) {
    title = t('Requesting transfer…', '正在发起传输…')
    detail = ''
    Icon = LoaderCircle
    active = false
  } else if (connection.status === 'connecting') {
    title = t('Connecting to AgentOS Desktop…', '正在连接 AgentOS Desktop…')
    detail = ''
    Icon = Laptop
  } else if (!sdk || discovery.state === 'disabled') {
    title = sdk
      ? t('Nearby Transfer is off', '附近传输已关闭')
      : t('Fenn is disconnected from AgentOS', 'Fenn 与 AgentOS 的连接已断开')
    detail = sdk
      ? t('Enable Nearby Transfer in AgentOS Desktop.', '请在 AgentOS Desktop 中开启附近传输。')
      : t(
          'Reconnect using the status light in the sidebar.',
          '点击侧栏底部的状态灯即可重新连接。',
        )
    Icon = WifiOff
    active = false
  } else if (discovery.state === 'unsupported') {
    title = t('An AgentOS update is needed', '需要更新本机 AgentOS')
    detail = t(
      'This Gateway cannot list AgentOS devices in Fenn. Update AgentOS Desktop on this computer to enable it.',
      '当前 Gateway 尚未提供设备列表。更新本机 AgentOS Desktop 后，即可在 Fenn 中选择接收设备。',
    )
    Icon = CircleAlert
    active = false
  } else if (discovery.state === 'denied') {
    title = t('Discovery permission denied', '附近发现权限未获授权')
    detail = t(
      'Allow nearby discovery for Fenn in AgentOS, then reopen Nearby Transfer.',
      '请在 AgentOS 中允许 Fenn 发现附近设备，再重新打开附近传输。',
    )
    Icon = CircleAlert
    active = false
  } else if (discovery.state === 'error') {
    title = t('Device discovery is unavailable', '暂时无法查找附近设备')
    detail = discovery.message
    Icon = CircleAlert
    active = false
  } else if (discovery.state === 'ready') {
    title = t('No nearby devices yet', '暂未发现附近设备')
    detail = t(
      'Turn on Nearby Transfer in AgentOS on the receiving device. Devices appear here automatically.',
      '在接收设备的 AgentOS 中开启附近传输，设备就会自动出现在这里。',
    )
  }
  return (
    <div className="nearby-discovery" data-active={active}>
      <div className="nearby-signal" aria-hidden="true">
        {active && (
          <>
            <span className="nearby-wave" />
            <span className="nearby-wave" />
          </>
        )}
        <span className="nearby-signal-core">
          <Icon className={sendingTo ? 'spin' : undefined} />
        </span>
      </div>
      <div className="nearby-discovery-caption" role="status" aria-atomic="true">
        <strong>{title}</strong>
        {detail && <p>{detail}</p>}
      </div>
    </div>
  )
}
