import { useEffect, useRef, useState } from 'react'
import { ChevronLeft, ChevronRight } from 'lucide-react'
import { basename, errorMessage, host, isImage } from './workspace'
import { EntryIcon, isAudio, isText, isVideo } from './FileIcon'
import { useT } from './i18n'
import { Tool } from './components/Tool'

const fileSize = (bytes: number) =>
  bytes < 1024
    ? `${bytes} B`
    : bytes < 1024 ** 2
      ? `${(bytes / 1024).toFixed(1)} KB`
      : `${(bytes / 1024 ** 2).toFixed(1)} MB`

export function FilePreview({ path, open }: { path: string; open: () => void }) {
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
  const [url, setUrl] = useState<string | null>()
  const [zip, setZip] = useState<Awaited<ReturnType<typeof host.zip>>>()
  const [error, setError] = useState('')
  useEffect(() => {
    let active = true
    const fail = (error: unknown) => {
      if (active) setError(errorMessage(error))
    }
    if (kind === 'zip')
      void host
        .zip(path)
        .then((value) => {
          if (active) setZip(value)
        })
        .catch(fail)
    else {
      const get = kind === 'text' ? host.readText : kind === 'thumbnail' ? host.thumbnail : host.asset
      void get(path)
        .then((value) => {
          if (active) setUrl(value)
        })
        .catch(fail)
    }
    return () => {
      active = false
    }
  }, [path, kind])

  const mediaError = () =>
    setError(t('This format is unavailable in the system preview.', '系统预览暂不支持此格式。'))
  if (error || url === null)
    return (
      <div className="preview-message">
        <EntryIcon path={path} />
        <h3>{basename(path)}</h3>
        <p>{error || t('No inline preview available.', '此文件无法内嵌预览。')}</p>
        <button className="secondary" onClick={open}>
          {t('Open externally', '用系统应用打开')}
        </button>
      </div>
    )
  if (zip)
    return (
      <section className="archive-preview">
        <h2>{basename(path)}</h2>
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
  if (url === undefined) return <p className="preview-message">{t('Loading preview…', '正在加载预览…')}</p>
  if (kind === 'text') return <TextPreview path={path} text={url} />
  if (kind === 'image' || kind === 'thumbnail')
    return <img className="image-preview" src={url} alt={basename(path)} onError={mediaError} />
  if (kind === 'audio')
    return (
      <div className="preview-message">
        <EntryIcon path={path} />
        <h3>{basename(path)}</h3>
        <audio controls src={url} onError={mediaError} />
      </div>
    )
  if (kind === 'video') return <video className="video-preview" controls src={url} onError={mediaError} />
  return <Pdf url={url} fail={(error) => setError(errorMessage(error))} />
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

function Pdf({ url, fail }: { url: string; fail: (error: unknown) => void }) {
  const t = useT()
  const canvas = useRef<HTMLCanvasElement>(null)
  const [document, setDocument] = useState<import('pdfjs-dist').PDFDocumentProxy>()
  const [pageNumber, setPage] = useState(1)
  const failRef = useRef(fail)
  failRef.current = fail
  useEffect(() => {
    let active = true
    let task: import('pdfjs-dist').PDFDocumentLoadingTask | undefined
    void Promise.all([import('pdfjs-dist'), import('pdfjs-dist/build/pdf.worker.min.mjs?url')])
      .then(([pdf, worker]) => {
        if (!active) return
        pdf.GlobalWorkerOptions.workerSrc = worker.default
        task = pdf.getDocument({ url, isEvalSupported: false })
        return task.promise.then((document) => {
          if (active) setDocument(document)
        })
      })
      .catch((error) => {
        if (active) failRef.current(error)
      })
    return () => {
      active = false
      void task?.destroy()
    }
  }, [url])
  useEffect(() => {
    if (!document) return
    let active = true
    let task: import('pdfjs-dist').RenderTask | undefined
    void document
      .getPage(pageNumber)
      .then((page) => {
        const surface = canvas.current
        if (!active || !surface) return
        const viewport = page.getViewport({ scale: 1.55 })
        surface.width = viewport.width
        surface.height = viewport.height
        task = page.render({ canvasContext: surface.getContext('2d')!, viewport })
        return task.promise
      })
      .catch((error) => {
        if (active) failRef.current(error)
      })
    return () => {
      active = false
      task?.cancel()
    }
  }, [document, pageNumber])
  return (
    <>
      <div className="pdf-controls">
        <Tool
          label={t('Previous page', '上一页')}
          disabled={pageNumber === 1}
          onClick={() => setPage(pageNumber - 1)}
        >
          <ChevronLeft />
        </Tool>
        <span>
          {pageNumber} / {document?.numPages ?? '…'}
        </span>
        <Tool
          label={t('Next page', '下一页')}
          disabled={!document || pageNumber === document.numPages}
          onClick={() => setPage(pageNumber + 1)}
        >
          <ChevronRight />
        </Tool>
      </div>
      <canvas className="pdf-canvas" ref={canvas} />
    </>
  )
}
