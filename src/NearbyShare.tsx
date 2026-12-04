import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from 'react'
import {
  ApiError,
  type AgentOSSDK,
  type TransferFileInfo,
  type TransferSession,
} from 'agentos-sdk-ts'
import { ExternalLink, File, Files, Folder, Radio, X } from 'lucide-react'
import { resolveNearbySession, type NearbyDevice } from './lib/nearby'
import { useT } from './i18n'
import { basename, errorMessage, host, sizeText, type ShareManifest } from './workspace'
import { Tool } from './components/Tool'
import { NearbyDiscovery } from './NearbyDiscovery'
import type { AgentConnection } from './useAgentConnection'

export type ShareSelection = { paths: string[]; folders: number }
type Job = {
  id: string
  peer: string
  state: string
  progress: number
  error?: string
  paused?: boolean
  /** Epoch milliseconds captured when the user started the send. */
  startedAt: number
}
const finished = (state: string) => ['completed', 'cancelled', 'failed', 'submitted'].includes(state)

/** Formats a record time: time only for today, date and time for earlier days. */
function formatJobTime(startedAt: number, locale: string) {
  const sameDay = new Date(startedAt).toDateString() === new Date().toDateString()
  return new Intl.DateTimeFormat(
    locale || undefined,
    sameDay ? { timeStyle: 'short' } : { dateStyle: 'short', timeStyle: 'short' },
  ).format(startedAt)
}

export function useNearbySharing(sdk: AgentOSSDK | null) {
  const t = useT()
  const [jobs, setJobs] = useState<Job[]>([])
  const currentSession = useRef(sdk)
  currentSession.current = sdk

  function track(job: Job) {
    setJobs((old) => [...old.filter((j) => j.id !== job.id), job])
  }
  const activeIds = jobs.filter((j) => !j.paused && !finished(j.state)).map((j) => j.id)
  const idsKey = JSON.stringify(activeIds)
  useEffect(() => {
    if (!sdk || !activeIds.length) return
    let stopped = false
    const failures = new Map<string, number>()
    let timer: ReturnType<typeof setTimeout>
    async function poll() {
      await Promise.all(
        activeIds.map(async (id) => {
          try {
            const info = await sdk!.transferkit.getStatus(id)
            failures.delete(id)
            if (!stopped)
              setJobs((old) =>
                old.map((j) =>
                  j.id === id && !finished(j.state)
                    ? { ...j, state: info.state, progress: info.progress, error: info.errorMessage }
                    : j,
                ),
              )
          } catch (e) {
            const count = (failures.get(id) ?? 0) + 1
            failures.set(id, count)
            if (!stopped && count >= 4)
              setJobs((old) =>
                old.map((j) =>
                  j.id === id && !finished(j.state) ? { ...j, paused: true, error: errorMessage(e) } : j,
                ),
              )
          }
        }),
      )
      if (!stopped) timer = setTimeout(() => void poll(), 1000)
    }
    void poll()
    return () => {
      stopped = true
      clearTimeout(timer)
    }
  }, [sdk, idsKey])

  async function send(files: TransferFileInfo[], peer: NearbyDevice) {
    if (!sdk) throw new Error(t('Connect to AgentOS Desktop', '请连接 AgentOS Desktop'))
    const startedAt = Date.now()
    const previous = await sdk.transferkit.listTransfers().catch(() => null)
    if (currentSession.current !== sdk) throw new Error(t('AgentOS disconnected', 'AgentOS 已断开'))
    const response = await sdk.transferkit.send({ targetDeviceId: peer.deviceId, files })
    const session = await resolveNearbySession(sdk, previous, response, peer.deviceId, files)
    // Same priority as the Nearby Transfer history in AgentOS Desktop: user name first.
    const peerName = peer.name || peer.deviceName || peer.deviceId
    if (!session) {
      track({
        id: crypto.randomUUID(),
        peer: peerName,
        state: 'submitted',
        progress: 0,
        error: t(
          'AgentOS accepted the request. Check its Nearby Transfer window for progress.',
          'AgentOS 已受理请求，请在其「附近传输」窗口查看进度。',
        ),
        startedAt,
      })
      return
    }
    track({
      id: session.transferId,
      peer: peerName,
      state: session.state,
      progress: session.progress,
      error: session.errorMessage,
      startedAt,
    })
  }
  async function cancel(id: string) {
    if (!sdk) throw new Error(t('Connect to AgentOS Desktop', '请连接 AgentOS Desktop'))
    await sdk.transferkit.cancel(id)
    setJobs((old) => old.map((j) => (j.id === id ? { ...j, paused: false, error: undefined } : j)))
  }
  return {
    jobs,
    send,
    cancel,
    retryStatus: (id: string) =>
      setJobs((old) => old.map((j) => (j.id === id ? { ...j, paused: false, error: undefined } : j))),
    dismiss: (id: string) => setJobs((old) => old.filter((j) => j.id !== id)),
  }
}
type Sharing = ReturnType<typeof useNearbySharing>

function ShareDialog({ title, close, children }: { title: string; close: () => void; children: ReactNode }) {
  const t = useT()
  const dialog = useRef<HTMLDialogElement>(null)
  const heading = useRef<HTMLHeadingElement>(null)
  useLayoutEffect(() => {
    const el = dialog.current!
    heading.current!.autofocus = true
    el.showModal()
    heading.current!.focus({ preventScroll: true })
    return () => el.close()
  }, [])
  return (
    <dialog
      ref={dialog}
      className="dialog share-dialog"
      aria-label={title}
      onCancel={(e) => {
        e.preventDefault()
        close()
      }}
    >
      <div className="dialog-heading">
        <h2 ref={heading} tabIndex={-1}>
          {title}
        </h2>
      </div>
      {children}
      <Tool label={t('Close', '关闭')} onClick={close}>
        <X />
      </Tool>
    </dialog>
  )
}

export function NearbyPicker({
  selection,
  connection,
  send,
  close,
}: {
  selection: ShareSelection
  connection: AgentConnection
  send: Sharing['send']
  close: () => void
}) {
  const t = useT()
  const pickerError = t(
    'Could not open the device picker. Check that AgentOS Desktop is installed and try again.',
    '无法打开设备选择器。请确认本机已安装 AgentOS Desktop 后重试。',
  )
  const [error, setError] = useState('')
  const [openingAgentOS, setOpeningAgentOS] = useState(false)
  const [sendingTo, setSendingTo] = useState<string | null>(null),
    lock = useRef(false)
  const [manifest, setManifest] = useState<ShareManifest | null>(null)
  const [scanError, setScanError] = useState('')
  const connected = connection.status === 'connected'
  useEffect(() => {
    setManifest(null)
    setScanError('')
    if (!connected) return
    const scan = host.prepareShare(selection.paths)
    let open = true,
      pending = true
    void scan.result
      .then((result) => {
        if (open) setManifest(result)
      })
      .catch((e) => {
        if (open) setScanError(errorMessage(e))
      })
      .finally(() => {
        pending = false
      })
    return () => {
      open = false
      if (pending) void scan.cancel().catch(() => {})
    }
  }, [selection.paths, connected])
  async function chooseInAgentOS() {
    if (lock.current) return
    lock.current = true
    setOpeningAgentOS(true)
    setError('')
    try {
      await host.openNearbyDevicePicker(selection.paths)
      close()
    } catch {
      setError(pickerError)
    } finally {
      lock.current = false
      setOpeningAgentOS(false)
    }
  }
  async function choose(peer: NearbyDevice) {
    if (lock.current || !manifest?.files.length) return
    lock.current = true
    setSendingTo(peer.deviceId)
    setError('')
    try {
      await send(manifest.files, peer)
      close()
    } catch (e) {
      if (e instanceof ApiError && e.status === 403) {
        setError(t(
          'AgentOS denied permission to send these files to this device.',
          'AgentOS 未授权向这台设备发送所选文件。',
        ))
      } else setError(errorMessage(e))
    } finally {
      lock.current = false
      setSendingTo(null)
    }
  }
  const countFiles = (n: number) =>
    t(`${n.toLocaleString()} ${n === 1 ? 'file' : 'files'}`, `${n.toLocaleString()} 个文件`)
  const folders = selection.folders,
    looseFiles = selection.paths.length - folders
  const single = selection.paths.length === 1
  const selectionLabel = single
    ? basename(selection.paths[0])
    : [
        folders && t(`${folders} ${folders === 1 ? 'folder' : 'folders'}`, `${folders} 个文件夹`),
        looseFiles && countFiles(looseFiles),
      ]
        .filter(Boolean)
        .join(' + ')
  const SelectionIcon = single ? (folders ? Folder : File) : Files
  return (
    <ShareDialog
      title={t('Nearby Transfer', '附近传输')}
      close={() => {
        if (!lock.current) close()
      }}
    >
      <div className="nearby-selection">
        <SelectionIcon aria-hidden="true" />
        <span title={selectionLabel}>{selectionLabel}</span>
        {manifest ? (
          <small>
            {folders > 0 && countFiles(manifest.files.length) + ' · '}
            {sizeText(manifest.totalSize)}
          </small>
        ) : (
          connected && !scanError && <small role="status">{t('Reading selection…', '正在读取…')}</small>
        )}
      </div>
      {manifest && !manifest.files.length && (
        <p role="status">
          {t('This selection contains no files to send in Fenn.', '所选项目中没有可在 Fenn 内发送的文件。')}
        </p>
      )}
      {!!manifest?.emptyFolders && (
        <p className="nearby-note">
          {t(
            `Fenn skips ${manifest.emptyFolders} empty ${manifest.emptyFolders === 1 ? 'folder' : 'folders'}.`,
            `在 Fenn 内发送时会略过 ${manifest.emptyFolders} 个空文件夹。`,
          )}
        </p>
      )}
      {!!manifest?.skippedEntries && (
        <p className="nearby-note">
          {t(
            `Fenn skips ${manifest.skippedEntries} ${manifest.skippedEntries === 1 ? 'link or special entry' : 'links or special entries'}. AgentOS reviews selected folders separately.`,
            `在 Fenn 内发送时会略过 ${manifest.skippedEntries} 个链接或特殊条目。AgentOS 会重新读取所选文件夹。`,
          )}
        </p>
      )}
      {manifest?.adjustsNames && (
        <p className="nearby-note">
          {t(
            'AgentOS normalizes some names on receipt, including names with leading dots.',
            '接收端的 AgentOS 会调整部分名称，例如去掉名称开头的点。',
          )}
        </p>
      )}
      {!scanError && (!manifest || manifest.files.length > 0) && (
        <NearbyDiscovery
          connection={connection}
          ready={!!manifest?.files.length && !openingAgentOS}
          sendingTo={sendingTo}
          choose={choose}
        />
      )}
      {(error || scanError) && <p role="alert">{error || scanError}</p>}
      <button
        type="button"
        className="secondary nearby-system-picker"
        disabled={openingAgentOS || !!sendingTo}
        onClick={() => void chooseInAgentOS()}
      >
        <ExternalLink aria-hidden="true" />
        {openingAgentOS
          ? t('Opening AgentOS…', '正在打开 AgentOS…')
          : t('Choose in AgentOS Desktop…', '在本机 AgentOS 中选择…')}
      </button>
    </ShareDialog>
  )
}

export function TransferStatus({ sharing, fail }: { sharing: Sharing; fail: (e: unknown) => void }) {
  const t = useT(),
    [open, setOpen] = useState(false)
  const labels: Record<TransferSession['state'] | 'submitted', string> = {
    pending: t('Waiting', '等待中'),
    preparing: t('Preparing', '准备中'),
    transferring: t('Transferring', '传输中'),
    completed: t('Completed', '已完成'),
    failed: t('Failed', '失败'),
    cancelled: t('Cancelled', '已取消'),
    submitted: t('Requested', '已发起'),
  }
  const latest = sharing.jobs[sharing.jobs.length - 1]
  if (!latest) return null
  const label = (job: Job) =>
    (labels[job.state as keyof typeof labels] || job.state) +
    (job.state === 'transferring' ? ' ' + Math.round(job.progress * 100) + '%' : '')
  return (
    <div className="nearby-activity">
      <button className="nearby-status" aria-expanded={open} onClick={() => setOpen(!open)}>
        <Radio />
        {label(latest)}
        {sharing.jobs.length > 1 && ' · ' + sharing.jobs.length}
      </button>
      {open && (
        <div className="nearby-jobs popover">
          {sharing.jobs.map((job) => (
            <div key={job.id}>
              <strong>
                {job.peer} · {label(job)}
              </strong>
              <small className="nearby-job-time">
                <time dateTime={new Date(job.startedAt).toISOString()}>
                  {formatJobTime(job.startedAt, document.documentElement.lang)}
                </time>
              </small>
              {job.error && <small>{job.error}</small>}
              {job.paused && (
                <button onClick={() => sharing.retryStatus(job.id)}>{t('Refresh Status', '刷新状态')}</button>
              )}
              {!finished(job.state) && (
                <button onClick={() => void sharing.cancel(job.id).catch(fail)}>{t('Cancel', '取消')}</button>
              )}
              {(finished(job.state) || !!job.error) && (
                <button onClick={() => sharing.dismiss(job.id)}>{t('Dismiss', '关闭')}</button>
              )}
            </div>
          ))}
        </div>
      )}
    </div>
  )
}
