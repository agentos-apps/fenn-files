import {
  AgentMessageHandler,
  AgentMessageType,
  AgentRoleType,
  ApiError,
  EventType,
  TaskStatusType,
  type AgentOSSDK,
  type AgentMessage,
  type AgentMessageChunk,
  type Completions,
  type Content,
  type EventToolReturn,
  type FunctionCall,
  type Session as AgentSession,
} from 'agentos-sdk-ts'
import { errorMessage, host, parent, type AgentConfig, type FileMatch, type PlannedChange } from './workspace'
import specification from './lib/file-tools.json'

export interface AgentHost {
  workspace: string
  cwd: string
  selection: string[]
  present: (card: FileCard) => void
  navigate: (path: string, newTab: boolean) => void
  terminal: (path: string, input: string) => Promise<void>
  changed: (paths: string[], canUndo: boolean) => void
  approve: (operation: string, target: string, purpose: string, preview: string) => Promise<boolean>
}
export type FileCard =
  | {
      kind: 'search'
      root: string
      cwd: string
      folder: string
      query: Record<string, unknown>
      files: FileMatch[]
      offset: number
      limit: number
    }
  | { kind: 'changes'; root: string; cwd: string; changes: PlannedChange[]; moving: boolean }

const approvalTools = new Set([
  'mkdir',
  'create_file',
  'open_file',
  'open_with',
  'open_in_terminal',
  'cp',
  'mv',
  'rm',
  'cp_many',
  'mv_many',
  'rm_many',
  'pty_input',
  'run_safe_command',
])
async function callFileTool(context: AgentHost, operation: string, args: Record<string, unknown>) {
  if (!context.workspace) throw new Error('Open a folder first')
  if (!specification.functions.some((tool) => tool.name === operation)) throw new Error('Unknown file tool')
  if (operation === 'get_file_selection') {
    const offset = Math.max(0, Number(args.offset) || 0)
    const limit = Math.min(500, Math.max(1, Number(args.limit) || 200))
    return { total: context.selection.length, paths: context.selection.slice(offset, offset + limit) }
  }
  const planning = ['mv', 'mv_many', 'preview_file_changes'].includes(operation)
  if (planning) {
    const sources = operation === 'mv' ? [args.source_path] : (args.source_paths ?? context.selection)
    args = { ...args, source_paths: sources }
  }
  const target = String(
    args.path ||
      args.destination_path ||
      args.directory_path ||
      args.folder_path ||
      args.paths ||
      args.command ||
      context.cwd,
  )
  const approve = async () => {
    if (
      !(await context.approve(operation, target, String(args.purpose ?? ''), JSON.stringify(args, null, 2)))
    )
      throw new Error('The user declined this action')
  }
  const modifying = !planning && approvalTools.has(operation)
  if (modifying) await approve()
  if (operation === 'pty_input') {
    if (typeof args.input !== 'string') throw new Error('Missing terminal input')
    await context.terminal(context.cwd, args.input)
    return {
      input: args.input,
      accepted: true,
      status: 'queued_in_terminal',
      executed: false,
      waiting_for_user_execution: !/[\r\n]/.test(args.input),
    }
  }
  const invokeTool = (outside: boolean) =>
    host.agent(context.workspace, context.cwd, planning ? 'preview_file_changes' : operation, args, outside)
  let result: Record<string, unknown>
  try {
    result = await invokeTool(modifying)
  } catch (e) {
    if (modifying || !errorMessage(e).includes('Access outside the active folder requires approval')) throw e
    await approve()
    result = await invokeTool(true)
  }
  if (planning) {
    const changes = result.changes as PlannedChange[]
    context.present({
      kind: 'changes',
      root: context.workspace,
      cwd: context.cwd,
      changes,
      moving:
        !!args.destination_folder || changes.some((row) => parent(row.source) !== parent(row.destination)),
    })
    return {
      status: 'preview_ready_for_user',
      count: changes.length,
      conflicts: changes.filter((c) => c.error).length,
      executed: false,
    }
  }
  if (operation === 'search_files_indexed') {
    const page = result.data as { folder_path: string; items: FileMatch[]; offset: number; limit: number }
    context.present({
      kind: 'search',
      root: context.workspace,
      cwd: context.cwd,
      folder: page.folder_path,
      query: args,
      files: page.items,
      offset: page.offset,
      limit: page.limit,
    })
  }
  if (operation === 'cd' && typeof result.cwd === 'string') {
    context.workspace = result.cwd
    context.cwd = result.cwd
    context.navigate(result.cwd, false)
  }
  if (typeof result.openDirectory === 'string') context.navigate(result.openDirectory, true)
  if (['mkdir', 'create_file', 'mv', 'cp', 'rm', 'mv_many', 'cp_many', 'rm_many'].includes(operation)) {
    const changes = (Array.isArray(result.items) ? result.items : [result]).flatMap((item) =>
      [item.path, item.source_path, item.destination_path].filter((p): p is string => typeof p === 'string'),
    )
    context.changed(changes, result.canUndo === true)
  }
  return result
}

export async function startSession(sdk: AgentOSSDK, config: AgentConfig): Promise<AgentSession> {
  const session = await sdk.agentkit.initSession({
    capability: {
      systemPrompt:
        'You are the Fenn Files sidebar assistant. Each user turn includes the current folder, local date/time and number of user-selected files. For natural-language file searches call search_files_indexed, applying filename, type, size or millisecond modification date filters; it displays selectable real files in the sidebar. For renaming or moving use one preview_file_changes call for the entire batch. Omit source_paths to use the current selection (including checked search results); get_file_selection gives the exact order for per-file new_names. When the user has explicitly selected files, use that scope for changes unless they request a different one. Only the user applies the preview. Do not claim it executed or try to execute via other tools. Read files using read_file, create with create_file and request other changes through the approval flow. Terminal input is queued, not command output.',
      llmConfig: config.modelId ? { modelId: config.modelId } : undefined,
      callbackOpenTool: { opentool: JSON.stringify(specification) },
    },
  })
  if (typeof session.sessionId !== 'string') throw new Error('AgentOS returned an invalid session')
  return { sessionId: session.sessionId }
}

export function agentRequestError(error: unknown): string {
  if (!(error instanceof ApiError)) return errorMessage(error)
  const detail = statusError(error.data)
  return detail && !detail.startsWith('<') ? `${detail} (HTTP ${error.status})` : error.message
}

export function isAgentSessionUnavailable(error: unknown): boolean {
  if (error instanceof ApiError && (error.status === 404 || error.status === 410)) return true
  return /\b(?:invalid session|session[ _-]+(?:not[ _-]+found|expired|closed|timeout))\b/i.test(
    agentRequestError(error),
  )
}

export class AgentStreamClosedError extends Error {
  constructor() {
    super('AgentKit closed the stream before sending a reply or task result')
  }
}

type ThoughtKind = 'reasoning' | 'planning'

export interface AgentThought {
  kind: ThoughtKind
  text: string
}

export interface AgentToolCall {
  kind: 'tool'
  id: string
  name?: string
  arguments?: unknown
  result?: unknown
  streaming?: boolean
}

export type AgentProcess = AgentThought | AgentToolCall | { kind: 'message'; id: number; text: string }

function thoughtKind(type: unknown): ThoughtKind | undefined {
  if (type === AgentMessageType.planning) return 'planning'
  if (type === AgentMessageType.reasoning || type === AgentMessageType.reasoningContent) return 'reasoning'
}

function record(value: unknown): Record<string, unknown> | undefined {
  return value && typeof value === 'object' && !Array.isArray(value)
    ? (value as Record<string, unknown>)
    : undefined
}

function messageText(content: unknown, kind?: ThoughtKind): string {
  if (typeof content === 'string') return content
  if (Array.isArray(content))
    return content
      .map((item) => messageText(item, kind))
      .filter(Boolean)
      .join('\n')
  const value = record(content)
  if (
    !value ||
    (value.type && value.type !== AgentMessageType.text && (!kind || thoughtKind(value.type) !== kind))
  )
    return ''
  return messageText(value.message ?? value.text ?? value.content, kind)
}

function statusError(value: unknown): string {
  if (typeof value === 'string') {
    const text = value.trim()
    if (!text.startsWith('{')) return text
    try {
      return statusError(JSON.parse(text)) || text
    } catch {
      return text
    }
  }
  if (!value || typeof value !== 'object') return ''
  const data = value as Record<string, unknown>
  return (
    statusError(data.error) ||
    statusError(data.message) ||
    statusError(data.description) ||
    statusError(data.code)
  )
}

function isChatReply(message: AgentMessage | AgentMessageChunk): boolean {
  return (
    message.role === AgentRoleType.agent &&
    message.to === AgentRoleType.user &&
    (message.type === AgentMessageType.text || message.type === AgentMessageType.contentList)
  )
}

interface ChatEvents {
  canCallTool: () => boolean
  task: (taskId: string) => void
  tools: (running: boolean) => void
  process: (item: AgentProcess) => void
  reply: (text: string, append: boolean) => void
  usage: (completions: Completions) => void
  done: (stopped: boolean) => void
  fail: (error: Error) => void
}

export class ChatHandler extends AgentMessageHandler {
  private sawChunk = false
  private hasReply = false
  private taskId?: string
  private terminal = false
  private thoughts = { reasoning: '', planning: '' }
  private previousReasoning = ''
  private inToolRound = false
  private readonly toolCallIds = new Set<string>()

  constructor(
    context: AgentHost,
    private events: ChatEvents,
  ) {
    super({
      tool: {
        async call(operation, args) {
          const stopped = { error: 'This AgentKit task is no longer active' }
          if (!events.canCallTool()) return stopped
          try {
            const result = await callFileTool(context, operation, args)
            return events.canCallTool() ? result : stopped
          } catch (error) {
            return { error: errorMessage(error) }
          }
        },
      },
    })
  }

  private accepts(message: AgentMessage | AgentMessageChunk): boolean {
    if (this.terminal || message.parentTaskId) return false
    if (this.taskId && message.taskId && this.taskId !== message.taskId) return false
    if (
      !this.taskId &&
      message.taskId &&
      message.role === AgentRoleType.agent &&
      (isChatReply(message) || message.type === AgentMessageType.taskStatus)
    ) {
      this.taskId = message.taskId
      this.events.task(message.taskId)
    }
    return true
  }

  private handleStatus(value: unknown) {
    const status = value && typeof value === 'object' && 'status' in value ? value.status : value
    if (typeof status !== 'string') return
    switch (
      status
        .trim()
        .toLowerCase()
        .replace(/[\s_-]+/g, '')
    ) {
      case TaskStatusType.toolsStart.toLowerCase():
        this.beginToolRound()
        break
      case TaskStatusType.toolsDone.toLowerCase():
        this.inToolRound = false
        if (this.thoughts.reasoning) {
          this.previousReasoning = [this.previousReasoning, this.thoughts.reasoning]
            .filter(Boolean)
            .join('\n\n')
          this.thoughts.reasoning = ''
        }
        this.events.tools(false)
        break
      case 'completed':
      case TaskStatusType.done:
        this.finish(false)
        break
      case 'stopped':
      case 'cancelled':
      case 'canceled':
      case TaskStatusType.stop:
        this.finish(true)
        break
      case 'sessionexpired':
      case 'sessiontimeout':
      case 'sessionclosed':
        this.onError(new Error('AgentKit session expired'))
        break
      case 'failed':
      case 'error':
      case TaskStatusType.exception:
        const detail = typeof value === 'string' ? '' : statusError(value)
        this.onError(new Error(detail || 'AgentKit task failed'))
    }
  }

  private showThought(kind: ThoughtKind, text: string, append: boolean) {
    if (!text) return
    this.thoughts[kind] = append ? this.thoughts[kind] + text : text
    const previous = kind === 'reasoning' ? this.previousReasoning : ''
    this.events.process({ kind, text: [previous, this.thoughts[kind]].filter(Boolean).join('\n\n') })
  }

  private showThoughts(frame: AgentMessage | AgentMessageChunk, payload: unknown, append: boolean) {
    if (frame.role !== AgentRoleType.agent && frame.role !== AgentRoleType.llm) return
    const kind = thoughtKind(frame.type)
    const inlineReasoning =
      'reasoningContent' in frame && typeof frame.reasoningContent === 'string'
        ? frame.reasoningContent
        : undefined
    if (inlineReasoning) this.showThought('reasoning', inlineReasoning, false)
    if (kind && !(kind === 'reasoning' && inlineReasoning))
      this.showThought(kind, messageText(payload, kind), append)
    if (frame.type !== AgentMessageType.contentList || !Array.isArray(payload)) return
    for (const kind of ['reasoning', 'planning'] as const) {
      const parts = payload.filter((part) => thoughtKind(record(part)?.type) === kind)
      if (kind !== 'reasoning' || !inlineReasoning) this.showThought(kind, messageText(parts, kind), append)
    }
  }

  private beginToolRound() {
    if (this.inToolRound) return
    this.inToolRound = true
    this.sawChunk = false
    this.events.tools(true)
  }

  private showToolCall(id: string, name: string, args: unknown, streaming?: boolean) {
    if (!this.toolCallIds.has(id)) {
      this.toolCallIds.add(id)
      this.beginToolRound()
    }
    this.events.process({
      kind: 'tool',
      id,
      name,
      ...(args === undefined ? {} : { arguments: args }),
      ...(streaming === undefined ? {} : { streaming }),
    })
  }

  private showTools(message: AgentMessage) {
    if (message.type === AgentMessageType.toolCalls && Array.isArray(message.content)) {
      for (const value of message.content) {
        const call = record(value)
        if (typeof call?.id !== 'string' || typeof call.name !== 'string') continue
        this.showToolCall(call.id, call.name, call.arguments)
      }
    } else if (message.type === AgentMessageType.toolReturn) {
      const result = record(message.content)
      if (typeof result?.id === 'string')
        this.events.process({ kind: 'tool', id: result.id, result: result.result })
    }
  }

  override async onFunctionCall(sessionId: string, call: FunctionCall) {
    if (!this.terminal && this.events.canCallTool()) {
      this.showToolCall(call.id, call.name, call.arguments)
    }
    const result = await super.onFunctionCall(sessionId, call)
    if (!this.terminal && this.events.canCallTool()) {
      this.events.process({ kind: 'tool', id: call.id, result: result.result })
    }
    return result
  }

  override async onStreamFunctionCall(
    sessionId: string,
    call: FunctionCall,
    emit: (result: EventToolReturn) => void,
  ) {
    if (!this.terminal && this.events.canCallTool()) {
      this.showToolCall(call.id, call.name, call.arguments, true)
    }
    await super.onStreamFunctionCall(sessionId, call, (event) => {
      if (!this.terminal && this.events.canCallTool()) {
        this.events.process({
          kind: 'tool',
          id: call.id,
          result: event.toolReturn.result,
          streaming: event.event !== EventType.DONE && event.event !== EventType.ERROR,
        })
      }
      emit(event)
    })
  }

  async onMessage(_: string, message: AgentMessage) {
    if (!this.accepts(message)) return
    const completions = message.completions
    if (completions && (completions.usage || completions.limits) && message.role !== AgentRoleType.user) {
      this.events.usage(completions)
    }
    if (message.role === AgentRoleType.agent && message.type === AgentMessageType.taskStatus) {
      this.handleStatus(message.content)
      return
    }
    this.showThoughts(message, message.content, false)
    this.showTools(message)
    if (!isChatReply(message)) return
    const text = messageText(message.content)
    if (text) {
      this.inToolRound = false
      this.events.reply(text, false)
      this.hasReply = true
      this.sawChunk = false
    }
  }

  async onChunk(_: string, chunk: AgentMessageChunk) {
    if (!this.accepts(chunk)) return
    if (chunk.role === AgentRoleType.agent && chunk.type === AgentMessageType.taskStatus) {
      this.handleStatus(chunk.part)
      return
    }
    this.showThoughts(chunk, chunk.part, true)
    if (!isChatReply(chunk)) return
    const text = messageText(chunk.part)
    if (!text) return
    this.inToolRound = false
    this.events.reply(text, this.sawChunk)
    this.hasReply = true
    this.sawChunk = true
  }

  private finish(stopped: boolean) {
    if (this.terminal) return
    this.terminal = true
    this.events.done(stopped)
  }

  async onDone() {
    if (this.terminal) return
    if (this.hasReply) this.finish(false)
    else await this.onError(new AgentStreamClosedError())
  }

  async onError(error: Error) {
    if (this.terminal) return
    this.terminal = true
    this.events.fail(error)
  }
}

export const sendChat = (
  sdk: AgentOSSDK,
  session: AgentSession,
  model: string,
  content: Content[],
  handler: ChatHandler,
) =>
  sdk.agentkit.chat(
    session,
    { content, isChunk: true, llmConfig: model ? { modelId: model } : undefined },
    handler,
  )
