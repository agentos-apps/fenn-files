import {
  Fragment,
  useCallback,
  useEffect,
  useRef,
  useState,
  type Dispatch,
  type FormEvent,
  type Ref,
  type SetStateAction,
} from 'react'
import { ArrowUp, BotMessageSquare, ChevronRight, Eraser, Plus, ShieldCheck, Square, X } from 'lucide-react'
import { ApiError, type Completions, type ModelInfo, type Session as AgentSession } from 'agentos-sdk-ts'
import {
  agentRequestError,
  AgentStreamClosedError,
  ChatHandler,
  isAgentSessionUnavailable,
  sendChat,
  startSession,
  type AgentHost,
  type AgentProcess,
  type FileCard,
} from './agent'
import { basename, errorMessage, host, type AgentConfig, type Outcome } from './workspace'
import { ChangesCard, SearchFilesCard } from './AgentFileCards'
import type { AgentConnection } from './useAgentConnection'
import { Tool } from './components/Tool'
import { AgentContextUsage, AgentModelPicker, supportsImageInput } from './AgentModelPicker'
import { AgentProcessGroup, AgentReply } from './AgentReply'
import { useT } from './i18n'

import { imageAttachment, type Attachment } from './attachments'
interface TurnMessage {
  role: 'turn'
  id: number
  text: string
  images: Attachment[]
  reply: string
  process: AgentProcess[]
  cards: FileCard[]
}
type Message = TurnMessage | { role: 'error' | 'status'; text: string }
interface Turn {
  id: number
  taskId?: string
  submitted: boolean
  stopping: boolean
}
interface ChatSession extends AgentSession {
  alwaysAllow: boolean
}
type ChatPhase = 'working' | 'tools' | 'replying' | 'stopping' | 'clearing'
type ApprovalDecision = 'decline' | 'approve' | 'always'

interface PendingApproval {
  operation: string
  workspace: string
  target: string
  purpose: string
  preview: string
  resolve: (decision: ApprovalDecision) => void
}

function AgentApproval({
  request,
  decide,
}: {
  request: PendingApproval
  decide: (decision: ApprovalDecision) => void
}) {
  const t = useT()
  const [expandedRequest, setExpandedRequest] = useState<PendingApproval>()
  const expanded = expandedRequest === request
  const titles: Record<string, string> = {
    mkdir: t('Create folder', '新建文件夹'),
    create_file: t('Create file', '新建文件'),
    mv: t('Move file', '移动文件'),
    cp: t('Copy file', '复制文件'),
    rm: t('Move to Trash', '移到废纸篓'),
    pty_input: t('Send terminal input', '输入到终端'),
    run_safe_command: t('Run command', '运行命令'),
  }
  const target = request.target || request.workspace

  return (
    <section className="agent-approval" aria-label={t('Agent action approval', '助手操作审批')}>
      <div className="agent-approval-heading" role="status">
        <ShieldCheck aria-hidden="true" />
        <strong>{titles[request.operation] ?? request.operation}</strong>
      </div>
      <div className="agent-approval-target" title={request.workspace + ' / ' + request.target}>
        {target}
      </div>
      <div className="agent-approval-actions">
        {(request.purpose || request.preview) && (
          <button
            type="button"
            className="agent-approval-toggle"
            aria-expanded={expanded}
            onClick={() => setExpandedRequest(expanded ? undefined : request)}
          >
            <ChevronRight aria-hidden="true" /> {t('Details', '详情')}
          </button>
        )}
        <div className="agent-approval-decisions">
          <button type="button" className="secondary" onClick={() => decide('decline')}>
            {t('Decline', '拒绝')}
          </button>
          <button
            type="button"
            className="secondary"
            title={t('Allow all actions in this session', '当前会话一直允许')}
            onClick={() => decide('always')}
          >
            {t('Always', '一直')}
          </button>
          <button
            type="button"
            className={request.operation.startsWith('rm') ? 'danger-button' : 'primary'}
            onClick={() => decide('approve')}
          >
            {t('Approve', '允许')}
          </button>
        </div>
      </div>
      {expanded && (
        <div
          className="agent-approval-details"
          tabIndex={0}
          role="region"
          aria-label={t('Approval details', '审批详情')}
        >
          {request.purpose && <p>{request.purpose}</p>}
          {request.preview && <pre>{request.preview}</pre>}
        </div>
      )}
    </section>
  )
}

export function AgentPanel({
  config,
  models,
  selectedModel,
  modelsLoading,
  setModel,
  draft,
  setDraft,
  draftRef,
  attachments,
  setAttachments,
  context,
  scopeKey,
  selectedPaths,
  mainSelection,
  showFiles,
  connection,
  reveal,
  close,
}: {
  config: AgentConfig
  models: ModelInfo[]
  selectedModel: ModelInfo | undefined
  modelsLoading: boolean
  setModel: (id: string) => void
  draft: string
  setDraft: Dispatch<SetStateAction<string>>
  draftRef: Ref<HTMLTextAreaElement>
  attachments: Attachment[]
  setAttachments: Dispatch<SetStateAction<Attachment[]>>
  context: () => Omit<AgentHost, 'approve' | 'present' | 'selection'>
  scopeKey: string
  selectedPaths: string[]
  mainSelection: Set<string>
  showFiles: (folder: string, paths: string[]) => void
  connection: AgentConnection
  reveal: () => void
  close: () => void
}) {
  const t = useT()
  const [messages, setMessages] = useState<Message[]>([])
  const [resultScope, setResultScope] = useState<{ key: string; main: Set<string>; paths: Set<string> }>()
  const checked =
    resultScope?.key === scopeKey && resultScope.main === mainSelection
      ? resultScope.paths
      : new Set<string>()
  const scope = checked.size ? [...checked] : selectedPaths
  const receipt = useRef('')
  function pickResults(paths: string[], on: boolean) {
    setResultScope((old) => {
      const next = new Set(old?.key === scopeKey && old.main === mainSelection ? old.paths : [])
      for (const p of paths) {
        if (on) next.add(p)
        else next.delete(p)
      }
      return { key: scopeKey, main: mainSelection, paths: next }
    })
  }
  function applied(result: Outcome) {
    const affected = result.items
      .filter((item) => !item.error)
      .flatMap((item) => (item.destination ? [item.source, item.destination] : [item.source]))
    context().changed(affected, result.canUndo)
    setResultScope(undefined)
    receipt.current = JSON.stringify({
      completed: result.items.filter((i) => !i.error).length,
      errors: result.errors.slice(0, 5),
    })
  }
  const [completions, setCompletions] = useState<Completions>()
  const [phase, setPhase] = useState<ChatPhase | null>(null)
  const [approval, setApproval] = useState<PendingApproval | null>(null)
  const pendingApproval = useRef<PendingApproval | null>(null)
  const session = useRef<ChatSession | null>(null)
  const nextTurnId = useRef(0)
  const activeTurn = useRef<Turn | null>(null)
  const scroll = useRef<HTMLDivElement>(null)
  const stickToBottom = useRef(true)
  const showError = useCallback((error: unknown) => {
    setMessages((previous) => [...previous, { role: 'error', text: errorMessage(error) }])
  }, [])
  const sdk = connection.status === 'connected' ? connection.sdk : null
  const acceptsImages = supportsImageInput(selectedModel)
  const busy = phase !== null
  const activeMessage = messages.find(
    (message): message is TurnMessage => message.role === 'turn' && message.id === activeTurn.current?.id,
  )
  const showingProcess = Boolean(activeMessage?.process.length || activeMessage?.reply)
  const blockedAttachments = attachments.length > 0 && !acceptsImages
  const canSend =
    !!sdk &&
    (!config.modelId || !!selectedModel) &&
    !blockedAttachments &&
    !!(draft.trim() || attachments.length)

  const settleApproval = useCallback((decision: ApprovalDecision, request = pendingApproval.current) => {
    if (!request || pendingApproval.current !== request) return
    pendingApproval.current = null
    setApproval(null)
    request.resolve(decision)
  }, [])

  useEffect(() => {
    setPhase(null)
    setCompletions(undefined)
    return () => {
      const turn = activeTurn.current
      activeTurn.current = null
      settleApproval('decline')
      const previous = session.current
      session.current = null
      if (sdk && previous && turn?.submitted) {
        void sdk.agentkit.stop({ sessionId: previous.sessionId, taskId: turn.taskId }).catch(() => {})
      }
    }
  }, [sdk, settleApproval])

  useEffect(() => {
    if (scroll.current && stickToBottom.current) scroll.current.scrollTop = scroll.current.scrollHeight
  }, [messages, phase, approval])

  function finishTurn(turn: Turn, stopped = false) {
    if (activeTurn.current !== turn) return
    activeTurn.current = null
    settleApproval('decline')
    setPhase(null)
    if (stopped && turn.submitted) {
      setMessages((previous) => [...previous, { role: 'status', text: t('Stopped.', '已停止。') }])
    }
  }

  function resetSession(interrupted = false) {
    session.current = null
    setCompletions(undefined)
    setMessages((previous) => [
      ...previous,
      {
        role: 'status',
        text: interrupted
          ? t(
              'The connection closed before AgentKit started the task. Your next message will start a new session.',
              'AgentKit 在任务开始前断开连接，下一条消息将开启新会话。',
            )
          : t(
              'This AgentKit session expired. Your next message will start a new session.',
              'AgentKit 会话已失效，下一条消息将开启新会话。',
            ),
      },
    ])
  }

  async function requestStop(turn: Turn) {
    if (!session.current || !sdk || !turn.taskId) return
    try {
      await sdk.agentkit.stop({ sessionId: session.current.sessionId, taskId: turn.taskId })
      finishTurn(turn, true)
    } catch (error) {
      if (activeTurn.current !== turn) return
      if (isAgentSessionUnavailable(error)) {
        resetSession()
        finishTurn(turn)
        return
      }
      turn.stopping = false
      setPhase('working')
      setMessages((previous) => [...previous, { role: 'error', text: agentRequestError(error) }])
    }
  }

  function stop() {
    const turn = activeTurn.current
    if (!turn || turn.stopping) return
    if (!turn.submitted) {
      finishTurn(turn)
      return
    }
    turn.stopping = true
    settleApproval('decline')
    setPhase('stopping')
    if (turn.taskId) void requestStop(turn)
  }

  async function clear() {
    if (busy || activeTurn.current) return
    const previous = session.current
    if (previous && sdk) {
      setPhase('clearing')
      try {
        await sdk.agentkit.clear({ sessionId: previous.sessionId })
      } catch (error) {
        if (session.current !== previous) return
        if (!isAgentSessionUnavailable(error)) {
          setMessages((messages) => [...messages, { role: 'error', text: agentRequestError(error) }])
          setPhase(null)
          return
        }
      }
      if (session.current !== previous) return
    }
    session.current = null
    setMessages([])
    setResultScope(undefined)
    receipt.current = ''
    setCompletions(undefined)
    setPhase(null)
  }

  async function send(event: FormEvent) {
    event.preventDefault()
    const text = draft.trim()
    if (busy || activeTurn.current || !sdk || !canSend) return
    const turn: Turn = { id: ++nextTurnId.current, submitted: false, stopping: false }
    activeTurn.current = turn
    const isCurrent = () => activeTurn.current === turn
    const canCallTool = () => isCurrent() && !turn.stopping
    function updateTurn(update: (message: TurnMessage) => TurnMessage) {
      setMessages((previous) =>
        previous.map((message) =>
          message.role === 'turn' && message.id === turn.id ? update(message) : message,
        ),
      )
    }
    const files = attachments
    const workspace = context()
    const scoped: AgentHost = {
      ...workspace,
      selection: scope,
      present: (card) => {
        if (canCallTool()) updateTurn((message) => ({ ...message, cards: [...message.cards, card] }))
      },
      approve: async (operation, target, purpose, preview) => {
        const current = session.current
        if (!canCallTool() || !current || pendingApproval.current) return false
        if (current.alwaysAllow) return true
        const decision = await new Promise<ApprovalDecision>((resolve) => {
          const request = { operation, workspace: workspace.workspace, target, purpose, preview, resolve }
          pendingApproval.current = request
          setApproval(request)
          reveal()
        })
        if (!canCallTool() || session.current !== current || decision === 'decline') return false
        if (decision === 'always') current.alwaysAllow = true
        return true
      },
    }
    stickToBottom.current = true
    setPhase('working')
    const fail = (error: unknown, starting = false) => {
      if (!isCurrent()) return
      finishTurn(turn)
      if (!starting && isAgentSessionUnavailable(error)) {
        resetSession()
        return
      }
      // A missing AgentKit session can close the stream before sending any task event.
      if (
        !starting &&
        !turn.taskId &&
        (error instanceof TypeError || error instanceof AgentStreamClosedError)
      ) {
        resetSession(true)
        return
      }
      const detail = agentRequestError(error)
      const title = starting
        ? t('Could not start an AgentKit session', '无法创建 AgentKit 会话')
        : t('AgentKit chat failed', 'AgentKit 聊天请求失败')
      const hint =
        starting && error instanceof ApiError && error.status === 502 && /connection refused/i.test(detail)
          ? '\n' +
            t(
              'Check LiteAgent under Settings → System Services in AgentOS Desktop.',
              '请到 AgentOS Desktop 的「设置 → 系统服务」检查 LiteAgent。',
            )
          : ''
      setMessages((previous) => [...previous, { role: 'error', text: `${title} · ${detail}${hint}` }])
    }

    let active = session.current
    const starting = !active
    try {
      active ??= { ...(await startSession(sdk, config)), alwaysAllow: false }
    } catch (error) {
      fail(error, true)
      return
    }
    if (!isCurrent()) {
      if (starting) void sdk.agentkit.clear({ sessionId: active.sessionId }).catch(() => {})
      return
    }
    session.current = active
    turn.submitted = true
    setDraft((current) => (current === draft ? '' : current))
    setAttachments((current) => current.filter((file) => !files.includes(file)))
    setMessages((previous) => [
      ...previous,
      { role: 'turn', id: turn.id, text, images: files, reply: '', process: [], cards: [] },
    ])
    try {
      await sendChat(
        sdk,
        active,
        config.modelId,
        [
          {
            type: 'text',
            message: JSON.stringify({
              activeFolder: workspace.cwd,
              localTime: new Date().toString(),
              selectedCount: scope.length,
              previousFileAction: receipt.current || undefined,
            }),
          },
          ...files.map((file) => ({ type: 'imageUrl', message: file.url })),
          ...(text ? [{ type: 'text', message: text }] : []),
        ],
        new ChatHandler(scoped, {
          canCallTool,
          task: (taskId) => {
            if (!isCurrent()) return
            turn.taskId = taskId
            if (turn.stopping) void requestStop(turn)
          },
          tools: (running) => {
            if (!canCallTool()) return
            setPhase(running ? 'tools' : 'working')
            if (running)
              updateTurn((message) =>
                message.reply.trim()
                  ? {
                      ...message,
                      reply: '',
                      process: [
                        ...message.process,
                        { kind: 'message', id: message.process.length, text: message.reply },
                      ],
                    }
                  : message,
              )
          },
          process: (item) => {
            if (!isCurrent()) return
            updateTurn((message) => {
              const index = message.process.findIndex((previous) =>
                item.kind === 'tool'
                  ? previous.kind === 'tool' && previous.id === item.id
                  : previous.kind === item.kind,
              )
              return {
                ...message,
                process:
                  index < 0
                    ? [...message.process, item]
                    : message.process.map((previous, position) =>
                        position === index ? { ...previous, ...item } : previous,
                      ),
              }
            })
          },
          reply: (text, append) => {
            if (!isCurrent()) return
            if (!turn.stopping) setPhase('replying')
            updateTurn((message) => ({ ...message, reply: append ? message.reply + text : text }))
          },
          usage: (value) => {
            if (isCurrent())
              setCompletions((previous) =>
                previous?.model === value.model
                  ? {
                      ...value,
                      limits: value.limits ?? previous.limits,
                      usage: value.usage ?? previous.usage,
                    }
                  : value,
              )
          },
          done: (stopped) => finishTurn(turn, stopped),
          fail,
        }),
      )
    } catch (error) {
      fail(error)
    }
  }

  async function attach() {
    if (!acceptsImages) return
    try {
      const path = await host.pick(false, true)
      if (!path) return
      const file = await imageAttachment(path)
      setAttachments((previous) => [...previous, file])
    } catch (error) {
      showError(error)
    }
  }

  return (
    <aside className="agent-panel">
      <div className="pane-heading">
        <h2>
          <BotMessageSquare /> Fenn Agent
        </h2>
        <div className="pane-actions">
          <Tool
            label={t('Clear chat', '清空聊天')}
            disabled={busy || !messages.length}
            onClick={() => void clear()}
          >
            <Eraser />
          </Tool>
          <Tool label={t('Close Agent', '关闭助手')} onClick={close}>
            <X />
          </Tool>
        </div>
      </div>
      <div
        className="agent-messages"
        ref={scroll}
        aria-live="polite"
        onScroll={(event) => {
          const area = event.currentTarget
          stickToBottom.current = area.scrollHeight - area.scrollTop - area.clientHeight < 48
        }}
      >
        {!messages.length && (
          <div className="agent-empty">
            <div className="agent-avatar">
              <BotMessageSquare />
            </div>
            <h3>{t('Ask about your files', '询问文件助手')}</h3>
            <p>
              {t(
                'Find files, or select items to review a rename or move.',
                '可以查找文件，或选中一组文件后核对改名、移动方案。',
              )}
            </p>
          </div>
        )}
        {messages.map((message, index) =>
          message.role === 'turn' ? (
            <Fragment key={`turn-${message.id}`}>
              <div className="chat-message user">
                {message.images.map((file, index) => (
                  <img key={index} src={file.url} alt={file.name} />
                ))}
                {message.text}
              </div>
              <AgentProcessGroup
                items={message.process}
                pending={message === activeMessage ? message.reply : ''}
                active={message === activeMessage}
                usingTools={message === activeMessage && phase === 'tools'}
                turnId={message.id}
                onOpenError={showError}
                onManualToggle={() => {
                  stickToBottom.current = false
                }}
              />
              {message.cards.map((card, index) =>
                card.kind === 'search' ? (
                  <SearchFilesCard
                    key={index}
                    card={card}
                    checked={checked}
                    pick={pickResults}
                    show={showFiles}
                  />
                ) : (
                  <ChangesCard key={index} card={card} changed={applied} />
                ),
              )}
              {message !== activeMessage && message.reply && (
                <AgentReply markdown={message.reply} id={String(message.id)} onOpenError={showError} />
              )}
            </Fragment>
          ) : (
            <div className={`chat-message ${message.role}`} key={index}>
              {message.text}
            </div>
          ),
        )}
        {phase === 'working' && !showingProcess && (
          <p className="agent-working">{t('Working…', '处理中…')}</p>
        )}
        {phase === 'tools' && !showingProcess && (
          <p className="agent-working">{t('Using tools…', '正在使用工具…')}</p>
        )}
        {phase === 'stopping' && <p className="agent-working">{t('Stopping…', '正在停止…')}</p>}
      </div>
      {approval && (
        <AgentApproval request={approval} decide={(decision) => settleApproval(decision, approval)} />
      )}
      <form className="agent-compose" onSubmit={(event) => void send(event)}>
        <div className="agent-scope" title={scope.length ? scope.slice(0, 8).join('\n') : context().cwd}>
          <span>
            {scope.length
              ? t(`Selected · ${scope.length} items`, `已选 ${scope.length} 项`)
              : t('Current folder', '当前目录') + ' · ' + basename(context().cwd)}
          </span>
          {checked.size > 0 && (
            <Tool
              label={t('Clear result selection', '清除结果选区')}
              onClick={() => setResultScope(undefined)}
            >
              <X />
            </Tool>
          )}
        </div>
        {attachments.length > 0 && (
          <div className="attachments">
            {attachments.map((file, index) => (
              <button
                type="button"
                key={index}
                title={t('Remove attachment', '移除附件')}
                onClick={() => setAttachments((previous) => previous.filter((_, i) => i !== index))}
              >
                {file.name}
                <X />
              </button>
            ))}
          </div>
        )}
        {blockedAttachments && (
          <p className="agent-attachment-hint" role="status">
            {t(
              'Choose an image-capable model or remove the attachments.',
              '请选择支持图片的模型，或移除附件。',
            )}
          </p>
        )}
        <textarea
          ref={draftRef}
          aria-label={t('Message Fenn Agent', '给 Fenn Agent 发消息')}
          value={draft}
          onChange={(event) => setDraft(event.target.value)}
          placeholder={t('Message Fenn Agent…', '给 Fenn Agent 发消息…')}
          onKeyDown={(event) => {
            if (event.key === 'Enter' && !event.shiftKey && !event.nativeEvent.isComposing) {
              event.preventDefault()
              event.currentTarget.form?.requestSubmit()
            }
          }}
        />
        <div className="compose-actions">
          {acceptsImages && (
            <Tool label={t('Attach image', '添加图片')} onClick={() => void attach()}>
              <Plus />
            </Tool>
          )}
          <AgentModelPicker
            models={models}
            selected={selectedModel}
            selectedId={config.modelId}
            loading={modelsLoading}
            disabled={busy}
            select={(id) => {
              if (id === config.modelId) return
              setCompletions(undefined)
              setModel(id)
            }}
          />
          <AgentContextUsage completions={completions} capacity={selectedModel?.contextWindowSize} />
          <div className="compose-submit">
            {busy && phase !== 'clearing' ? (
              <Tool label={t('Stop', '停止')} disabled={phase === 'stopping'} onClick={stop}>
                <Square />
              </Tool>
            ) : (
              <button
                type="submit"
                className="send-button"
                aria-label={t('Send', '发送')}
                disabled={busy || !canSend}
              >
                <ArrowUp />
              </button>
            )}
          </div>
        </div>
      </form>
    </aside>
  )
}
