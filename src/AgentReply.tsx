import { memo, useState, type MouseEvent } from 'react'
import { Activity, Brain, ChevronRight, ListChecks, Wrench } from 'lucide-react'
import Markdown, { type Components } from 'react-markdown'
import remarkGfm from 'remark-gfm'
import type { AgentProcess } from './agent'
import { useT } from './i18n'
import { desktop, host } from './workspace'

const markdownPlugins = [remarkGfm]
const markdownComponents: Components = {
  a: ({ href, title, children }) =>
    href ? (
      <a href={href} title={title} target={href.startsWith('#') ? undefined : '_blank'} rel="noreferrer">
        {children}
      </a>
    ) : (
      <span>{children}</span>
    ),
  img: ({ src, alt, title }) =>
    src ? (
      <img src={src} alt={alt ?? ''} title={title} loading="lazy" referrerPolicy="no-referrer" />
    ) : (
      <span>{alt}</span>
    ),
  table: ({ children }) => (
    <div className="agent-reply-table">
      <table>{children}</table>
    </div>
  ),
}

function markdownUrl(url: string, key: string) {
  if (/^https?:\/\//i.test(url)) return url
  if (key === 'href' && (url.startsWith('#') || /^mailto:/i.test(url))) return url
}

export const AgentReply = memo(function AgentReply({
  markdown,
  id,
  process,
  onOpenError,
}: {
  markdown: string
  id: string
  process?: boolean
  onOpenError: (error: unknown) => void
}) {
  function openLink(event: MouseEvent<HTMLDivElement>) {
    if (!desktop || event.defaultPrevented || !(event.target instanceof Element)) return
    const href = event.target.closest('a')?.getAttribute('href')
    if (!href || href.startsWith('#')) return
    event.preventDefault()
    void host.openUrl(href).catch(onOpenError)
  }

  return (
    <div
      className={process ? 'agent-reply agent-process-message' : 'chat-message assistant agent-reply'}
      onClick={openLink}
    >
      <Markdown
        skipHtml
        remarkPlugins={markdownPlugins}
        components={markdownComponents}
        remarkRehypeOptions={{ clobberPrefix: `agent-reply-${id}-` }}
        urlTransform={markdownUrl}
      >
        {markdown}
      </Markdown>
    </div>
  )
})

function displayValue(value: unknown) {
  return typeof value === 'string' ? value : JSON.stringify(value, null, 2)
}

type ProcessDetail = Exclude<AgentProcess, { kind: 'message' }>

function AgentProcessBlock({
  item,
  active,
  onManualToggle,
}: {
  item: ProcessDetail
  active: boolean
  onManualToggle: () => void
}) {
  const t = useT()
  const [open, setOpen] = useState(item.kind !== 'tool')
  const tool = item.kind === 'tool' ? item : undefined
  const Icon = tool ? Wrench : item.kind === 'planning' ? ListChecks : Brain
  const label = tool
    ? tool.name || t('Tool Call', '工具调用')
    : item.kind === 'planning'
      ? t('Plan', '计划')
      : t('Thought Process', '思考过程')
  const failed =
    tool?.result && typeof tool.result === 'object' && 'error' in tool.result && Boolean(tool.result.error)
  const status =
    tool &&
    (tool.result !== undefined && !tool.streaming
      ? failed
        ? t('Failed', '失败')
        : t('Completed', '已完成')
      : active
        ? t('Running', '执行中')
        : t('No result', '未返回结果'))

  return (
    <details className="agent-process" open={open}>
      <summary
        onClick={(event) => {
          event.preventDefault()
          onManualToggle()
          setOpen((value) => !value)
        }}
      >
        <ChevronRight className="agent-process-chevron" aria-hidden="true" />
        <Icon aria-hidden="true" />
        <span className="agent-process-label" title={label}>
          {label}
        </span>
        {status && <span className={failed ? 'agent-process-error' : 'agent-process-status'}>{status}</span>}
      </summary>
      {item.kind === 'tool' ? (
        open && (
          <div className="agent-process-content">
            {item.arguments !== undefined && (
              <div>
                <div className="agent-process-caption">{t('Arguments', '参数')}</div>
                <pre>{displayValue(item.arguments)}</pre>
              </div>
            )}
            {item.result !== undefined && (
              <div>
                <div className="agent-process-caption">{t('Result', '结果')}</div>
                <pre>{displayValue(item.result)}</pre>
              </div>
            )}
          </div>
        )
      ) : (
        <div className="agent-process-content agent-thought">{item.text}</div>
      )}
    </details>
  )
}

export function AgentProcessGroup({
  items,
  pending,
  active,
  usingTools,
  turnId,
  onManualToggle,
  onOpenError,
}: {
  items: AgentProcess[]
  pending: string
  active: boolean
  usingTools: boolean
  turnId: number
  onManualToggle: () => void
  onOpenError: (error: unknown) => void
}) {
  const t = useT()
  const [manual, setManual] = useState<{ active: boolean; open: boolean }>()
  const open = manual?.active === active ? manual.open : active
  if (!items.length && !pending.trim()) return null
  const status = active
    ? usingTools
      ? t('Using tools…', '正在使用工具…')
      : t('Running', '进行中')
    : t(`${items.length} ${items.length === 1 ? 'item' : 'items'}`, `${items.length} 项`)

  return (
    <details className="agent-process agent-run-process" open={open}>
      <summary
        onClick={(event) => {
          event.preventDefault()
          onManualToggle()
          setManual({ active, open: !open })
        }}
      >
        <ChevronRight className="agent-process-chevron" aria-hidden="true" />
        <Activity aria-hidden="true" />
        <span className="agent-process-label">{t('Execution Activity', '执行过程')}</span>
        <span className="agent-process-status">{status}</span>
      </summary>
      <div className="agent-run-content">
        {items.map((item) =>
          item.kind === 'message' ? (
            <AgentReply
              key={`message-${item.id}`}
              id={`${turnId}-message-${item.id}`}
              markdown={item.text}
              process
              onOpenError={onOpenError}
            />
          ) : (
            <AgentProcessBlock
              key={item.kind === 'tool' ? `tool-${item.id}` : item.kind}
              item={item}
              active={active}
              onManualToggle={onManualToggle}
            />
          ),
        )}
        {pending.trim() && (
          <AgentReply id={`${turnId}-pending`} markdown={pending} process onOpenError={onOpenError} />
        )}
      </div>
    </details>
  )
}
