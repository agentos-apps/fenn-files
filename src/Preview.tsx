import { useCallback, useEffect, useState, type ReactNode } from 'react'
import { basename, host } from './workspace'
import { EntryIcon } from './FileIcon'
import { useT } from './i18n'
import { PdfPreview } from './PdfPreview'
import OfficePreview from './OfficePreview'
import { CodePreview, codeLanguage } from './CodePreview'
import { PreviewPlaceholder } from './components/PreviewPlaceholder'
import { PreviewScroll } from './components/PreviewScroll'
import { isOfficePath, standardPreviewKind, type PreviewContext, type StandardPreviewKind } from './previewKind'

const fileSize = (bytes: number) =>
  bytes < 1024
    ? `${bytes} B`
    : bytes < 1024 ** 2
      ? `${(bytes / 1024).toFixed(1)} KB`
      : `${(bytes / 1024 ** 2).toFixed(1)} MB`

function scroll(inspector: boolean, body: ReactNode) {
  return <PreviewScroll enabled={inspector}>{body}</PreviewScroll>
}

export function FilePreview({ codeViewer = false, ...ctx }: PreviewContext & { codeViewer?: boolean }) {
  const { path, inspector, entry } = ctx
  if (isOfficePath(path)) return <OfficePreview {...ctx} />
  const kind = standardPreviewKind(path)
  const language = codeViewer ? codeLanguage(path) : undefined
  if (language && (kind === 'text' || kind === 'none'))
    return <CodePreview path={path} language={language} inspector={inspector} entry={entry} />
  return <StandardFilePreview kind={kind} {...ctx} />
}

function StandardFilePreview({ kind, ...ctx }: PreviewContext & { kind: StandardPreviewKind }) {
  if (kind === 'none') return <PreviewPlaceholder {...ctx} />
  return <FetchedFilePreview kind={kind} {...ctx} />
}

function FetchedFilePreview({
  kind,
  path,
  inspector = false,
  entry,
}: PreviewContext & { kind: Exclude<StandardPreviewKind, 'none'> }) {
  const t = useT()
  const [content, setContent] = useState<string | Awaited<ReturnType<typeof host.zip>> | null>(null)
  const [loading, setLoading] = useState(true)
  useEffect(() => {
    let active = true
    setLoading(true)
    const get =
      kind === 'zip'
        ? host.zip(path)
        : kind === 'text'
          ? host.readText(path).then(({ content }) => content)
          : kind === 'thumbnail'
            ? host.thumbnail(path)
            : host.asset(path)
    void get
      .then((value) => {
        if (active) setContent(value)
      })
      .catch(() => {
        if (active) setContent(null)
      })
      .finally(() => {
        if (active) setLoading(false)
      })
    return () => {
      active = false
    }
  }, [path, kind])

  const name = basename(path)
  const showFallback = useCallback(() => setContent(null), [])
  const waiting = <PreviewPlaceholder path={path} loading={loading} inspector={inspector} entry={entry} />
  if (content === null) return waiting
  if (typeof content !== 'string') {
    const zip = content
    return scroll(
      !!inspector,
      <section className="archive-preview">
        <h2>{name}</h2>
        <p>
          {zip.total} {t('items', '项')} · {fileSize(zip.size)}
        </p>
        <ul>
          {zip.items.map((item, index) => (
            <li key={index}>
              <EntryIcon path={item.name} directory={item.directory} />
              <span>{item.name}</span>
              <small>{item.directory ? '' : fileSize(item.size)}</small>
            </li>
          ))}
        </ul>
        {zip.items.length < zip.total && <p>{t('Showing the first 1,000 entries.', '显示前 1,000 项。')}</p>}
      </section>,
    )
  }
  if (kind === 'text') return scroll(!!inspector, <TextPreview path={path} text={content} />)
  if (kind === 'image' || kind === 'thumbnail')
    return scroll(!!inspector, <img className="image-preview" src={content} alt={name} onError={showFallback} />)
  if (kind === 'audio')
    return scroll(
      !!inspector,
      inspector ? (
        <audio className="audio-preview" controls src={content} onError={showFallback} />
      ) : (
        <div className="preview-message">
          <EntryIcon path={path} />
          <h3>{name}</h3>
          <audio controls src={content} onError={showFallback} />
        </div>
      ),
    )
  if (kind === 'video')
    return scroll(!!inspector, <video className="video-preview" controls src={content} onError={showFallback} />)
  return scroll(!!inspector, <PdfPreview url={content} fail={showFallback} placeholder={waiting} />)
}

function TextPreview({ path, text }: { path: string; text: string }) {
  const [highlighted, setHighlighted] = useState('')
  useEffect(() => {
    let live = true
    const ext = basename(path).toLowerCase().split('.').pop() ?? ''
    if (text.length <= 120000 && !['txt', 'log', 'csv', 'tsv', 'lock'].includes(ext)) {
      void import('./highlight')
        .then(({ highlight }) => {
          if (live) setHighlighted(highlight(ext, text))
        })
        .catch(() => {})
    }
    return () => {
      live = false
    }
  }, [path, text])
  return highlighted ? (
    <pre className="text-preview">
      <code dangerouslySetInnerHTML={{ __html: highlighted }} />
    </pre>
  ) : (
    <pre className="text-preview">{text}</pre>
  )
}