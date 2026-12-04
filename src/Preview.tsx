import { useCallback, useEffect, useState } from 'react'
import { basename, host, isImage } from './workspace'
import { EntryIcon, isAudio, isText, isVideo } from './FileIcon'
import { useT } from './i18n'
import { PdfPreview } from './PdfPreview'
import OfficePreview from './OfficePreview'
import { PreviewPlaceholder } from './components/PreviewPlaceholder'

const officeFile = /\.(doc[xm]?|xls[xm]?|ppt[xm]?|ppsx)$/i

const fileSize = (bytes: number) =>
  bytes < 1024
    ? `${bytes} B`
    : bytes < 1024 ** 2
      ? `${(bytes / 1024).toFixed(1)} KB`
      : `${(bytes / 1024 ** 2).toFixed(1)} MB`

export function FilePreview({ path }: { path: string }) {
  return officeFile.test(path) ? <OfficePreview key={path} path={path} /> : <StandardFilePreview path={path} />
}

function StandardFilePreview({ path }: { path: string }) {
  const t = useT()
  const kind = isImage(path)
    ? 'image'
    : isAudio(path)
      ? 'audio'
      : isVideo(path)
        ? 'video'
        : /\.pdf$/i.test(path)
          ? 'pdf'
          : /\.zip$/i.test(path)
            ? 'zip'
            : isText(path)
              ? 'text'
              : 'thumbnail'
  const [content, setContent] = useState<string | Awaited<ReturnType<typeof host.zip>> | null>(null)
  useEffect(() => {
    let active = true
    const get =
      kind === 'zip' ? host.zip : kind === 'text' ? host.readText : kind === 'thumbnail' ? host.thumbnail : host.asset
    void get(path)
      .then((value) => {
        if (active) setContent(value)
      })
      .catch(() => {})
    return () => {
      active = false
    }
  }, [path, kind])

  const name = basename(path)
  const showFallback = useCallback(() => setContent(null), [])
  const placeholder = <PreviewPlaceholder path={path} />
  if (content === null) return placeholder
  if (typeof content !== 'string') {
    const zip = content
    return (
      <section className="archive-preview">
        <h2>{name}</h2>
        <p>
          {zip.total} {t('items', '项')} · {fileSize(zip.size)}
        </p>
        <ul>
          {zip.items.map((entry, index) => (
            <li key={index}>
              <EntryIcon path={entry.name} directory={entry.directory} />
              <span>{entry.name}</span>
              <small>{entry.directory ? '' : fileSize(entry.size)}</small>
            </li>
          ))}
        </ul>
        {zip.items.length < zip.total && <p>{t('Showing the first 1,000 entries.', '显示前 1,000 项。')}</p>}
      </section>
    )
  }
  if (kind === 'text') return <TextPreview path={path} text={content} />
  if (kind === 'image' || kind === 'thumbnail')
    return <img className="image-preview" src={content} alt={name} onError={showFallback} />
  if (kind === 'audio')
    return (
      <div className="preview-message">
        <EntryIcon path={path} />
        <h3>{name}</h3>
        <audio controls src={content} onError={showFallback} />
      </div>
    )
  if (kind === 'video') return <video className="video-preview" controls src={content} onError={showFallback} />
  return <PdfPreview url={content} fail={showFallback} placeholder={placeholder} />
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
