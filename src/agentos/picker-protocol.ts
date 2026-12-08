import type { HostEntry as FileManagerEntry } from './files'
export type PickerMode = 'browse' | 'open' | 'directory' | 'save'

export type PickerConfig = {
  mode: PickerMode
  requestId?: string
  multiple: boolean
  accept: string[]
  initialPath?: string
  suggestedName: string
  returnOrigin?: string
}

export type PickerFile = {
  name: string
  path: string
  kind: string
  size?: number
  mimeType?: string
}

export type PickerResult = {
  type: 'fenn:file-picker-result'
  source: 'fenn-files'
  requestId?: string
  mode: 'open' | 'directory' | 'save'
  ok: boolean
  canceled: boolean
  paths: string[]
  files: PickerFile[]
  savePath?: string
  directoryPath?: string
}

const validOriginPattern = /^(\*|https?:\/\/[^/]+)$/i

export function parsePickerConfig(params: URLSearchParams): PickerConfig {
  const requestedMode = params.get('mode') ?? params.get('picker') ?? 'browse'
  const mode =
    requestedMode === 'save'
      ? 'save'
      : requestedMode === 'directory' ||
          requestedMode === 'folder' ||
          requestedMode === 'pick-directory' ||
          requestedMode === 'pick-folder'
        ? 'directory'
        : requestedMode === 'open' || requestedMode === 'pick'
          ? 'open'
          : 'browse'
  const accept = (params.get('accept') ?? '')
    .split(',')
    .map((value) => value.trim().toLocaleLowerCase())
    .filter(Boolean)
  const returnOrigin = normalizeOrigin(params.get('returnOrigin') ?? params.get('hostOrigin'))

  return {
    mode,
    requestId: params.get('requestId') || undefined,
    multiple: mode === 'open' && parseBoolean(params.get('multiple')),
    accept,
    initialPath: params.get('initialPath') || params.get('path') || undefined,
    suggestedName: params.get('suggestedName') ?? params.get('filename') ?? '',
    returnOrigin,
  }
}

export function entryMatchesAccept(entry: FileManagerEntry, accept: string[]): boolean {
  if (entry.kind === 'directory') return true
  if (accept.length === 0) return true
  const name = entry.name.toLocaleLowerCase()
  const mimeType = (entry.mimeType ?? '').toLocaleLowerCase()
  return accept.some((token) => {
    if (token === '*/*' || token === '*') return true
    if (token.startsWith('.')) return name.endsWith(token)
    if (token.endsWith('/*')) return mimeType.startsWith(token.slice(0, -1))
    return mimeType === token
  })
}

export function pickerFileFromEntry(entry: FileManagerEntry): PickerFile {
  return {
    name: entry.name,
    path: entry.path,
    kind: entry.kind,
    ...(entry.size == null ? {} : { size: entry.size }),
    ...(entry.mimeType ? { mimeType: entry.mimeType } : {}),
  }
}

export function postPickerResult(
  config: PickerConfig,
  result: Omit<PickerResult, 'type' | 'source' | 'requestId'>,
): void {
  if (config.mode === 'browse') return
  const message: PickerResult = {
    type: 'fenn:file-picker-result',
    source: 'fenn-files',
    ...(config.requestId ? { requestId: config.requestId } : {}),
    ...result,
  }
  const targetOrigin = config.returnOrigin ?? '*'
  if (window.parent !== window) window.parent.postMessage(message, targetOrigin)
  if (window.opener && window.opener !== window.parent) window.opener.postMessage(message, targetOrigin)
  // A native CEF picker is a top-level WebApp surface rather than an iframe
  // or popup. Echo the typed result to the same document so the trusted CEF
  // host bridge can forward it to Flutter and complete the pending chooser.
  if (window.parent === window && (!window.opener || window.opener === window)) {
    window.postMessage(message, targetOrigin)
  }
}

function parseBoolean(value: string | null): boolean {
  return value === '1' || value === 'true' || value === 'yes'
}

function normalizeOrigin(value: string | null): string | undefined {
  if (!value || !validOriginPattern.test(value)) return undefined
  if (value === '*') return value
  try {
    return new URL(value).origin
  } catch {
    return undefined
  }
}
