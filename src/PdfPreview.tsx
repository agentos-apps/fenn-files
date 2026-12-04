import { memo, useEffect, useRef, useState, type ReactNode } from 'react'
import type { PDFDocumentLoadingTask, PDFDocumentProxy, PDFPageProxy, RenderTask } from 'pdfjs-dist'
import { useT } from './i18n'

export function PdfPreview({
  url,
  fail,
  placeholder,
}: {
  url: string
  fail: () => void
  placeholder: ReactNode
}) {
  const t = useT()
  const pages = useRef<HTMLDivElement>(null)
  const [source, setSource] = useState<{ doc: PDFDocumentProxy; aspectRatio: number }>()
  const [nearby, setNearby] = useState(() => new Set<number>())

  useEffect(() => {
    let active = true
    let task: PDFDocumentLoadingTask | undefined
    void Promise.all([import('pdfjs-dist'), import('pdfjs-dist/build/pdf.worker.min.mjs?url')])
      .then(async ([pdf, worker]) => {
        if (!active) return
        pdf.GlobalWorkerOptions.workerSrc = worker.default
        task = pdf.getDocument({ url, isEvalSupported: false })
        const doc = await task.promise
        if (!active) return
        const firstPage = await doc.getPage(1)
        const { width, height } = firstPage.getViewport({ scale: 1 })
        if (active) setSource({ doc, aspectRatio: width / height })
      })
      .catch(() => {
        if (active) fail()
      })
    return () => {
      active = false
      void task?.destroy().catch(() => {})
    }
  }, [url, fail])

  useEffect(() => {
    const list = pages.current
    if (!source || !list) return
    const observer = new IntersectionObserver(
      (entries) =>
        setNearby((previous) => {
          const next = new Set(previous)
          for (const { target, isIntersecting } of entries) {
            const pageNumber = Number((target as HTMLElement).dataset.pdfPage)
            if (isIntersecting) next.add(pageNumber)
            else next.delete(pageNumber)
          }
          return next
        }),
      { root: list.closest('.preview-scroll, .agent-inline-preview'), rootMargin: '250px 0px' },
    )
    for (const page of list.children) observer.observe(page)
    return () => observer.disconnect()
  }, [source])

  if (!source) return placeholder
  return (
    <div
      ref={pages}
      className="pdf-pages"
      role="region"
      aria-label={t('PDF Preview', 'PDF 预览')}
      tabIndex={0}
      onKeyDown={(event) => {
        if (
          !event.metaKey &&
          !event.ctrlKey &&
          !event.altKey &&
          ['ArrowUp', 'ArrowDown', 'PageUp', 'PageDown', 'Home', 'End', ' '].includes(event.key)
        )
          event.stopPropagation()
      }}
    >
      {Array.from({ length: source.doc.numPages }, (_, index) => {
        const number = index + 1
        return (
          <PdfPage
            key={number}
            doc={source.doc}
            number={number}
            estimatedAspectRatio={source.aspectRatio}
            visible={nearby.has(number)}
            fail={fail}
          />
        )
      })}
    </div>
  )
}

const PdfPage = memo(function PdfPage({
  doc,
  number,
  estimatedAspectRatio,
  visible,
  fail,
}: {
  doc: PDFDocumentProxy
  number: number
  estimatedAspectRatio: number
  visible: boolean
  fail: () => void
}) {
  const t = useT()
  const canvas = useRef<HTMLCanvasElement>(null)
  const [aspectRatio, setAspectRatio] = useState(estimatedAspectRatio)

  useEffect(() => {
    const surface = canvas.current
    if (!visible || !surface) return
    let active = true
    let page: PDFPageProxy | undefined
    let task: RenderTask | undefined
    void doc
      .getPage(number)
      .then((loadedPage) => {
        if (!active) return
        page = loadedPage
        const { width, height } = page.getViewport({ scale: 1 })
        setAspectRatio(width / height)
        // Cover the sidebar at Retina resolution and bound the canvas for tall pages.
        const viewport = page.getViewport({ scale: Math.min(1000 / width, 4096 / height) })
        surface.width = Math.max(1, Math.ceil(viewport.width))
        surface.height = Math.max(1, Math.ceil(viewport.height))
        const context = surface.getContext('2d')
        if (!context) throw new Error('Unable to create a PDF canvas')
        task = page.render({ canvasContext: context, viewport })
        return task.promise
      })
      .catch(() => {
        if (active) fail()
      })
    return () => {
      active = false
      task?.cancel()
      page?.cleanup()
      surface.width = 0
      surface.height = 0
    }
  }, [doc, fail, number, visible])

  return (
    <div className="pdf-page" data-pdf-page={number} style={{ aspectRatio }}>
      {visible && <canvas ref={canvas} role="img" aria-label={t(`Page ${number}`, `第 ${number} 页`)} />}
    </div>
  )
})
