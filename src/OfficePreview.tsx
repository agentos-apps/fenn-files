import { useEffect, useRef, useState } from 'react'
import type { DocumentViewer, ViewerClient } from '@zrimo/viewer'
import { PreviewPlaceholder } from './components/PreviewPlaceholder'
import { PreviewScroll } from './components/PreviewScroll'
import type { PreviewContext } from './previewKind'
import { useT } from './i18n'
import { basename, host } from './workspace'

type PreviewState =
  | { status: 'loading' | 'unavailable' }
  | { status: 'ready'; sheets: readonly string[] }

export default function OfficePreview({ path, inspector = false, entry }: PreviewContext) {
  const t = useT()
  const placeholder = (loading?: boolean) => (
    <PreviewPlaceholder path={path} loading={loading} inspector={inspector} entry={entry} />
  )
  const viewport = useRef<HTMLDivElement>(null)
  const viewer = useRef<DocumentViewer | null>(null)
  const [state, setState] = useState<PreviewState>({ status: 'loading' })
  const [quickLookUrl, setQuickLookUrl] = useState<string | null>(null)
  const [sheet, setSheet] = useState(0)

  useEffect(() => {
    const fileName = basename(path)
    if (/\.ppt$/i.test(fileName)) {
      let active = true
      setQuickLookUrl(null)
      setState({ status: 'loading' })
      void host.thumbnail(path).then((thumb) => {
        if (!active) return
        if (thumb) {
          setQuickLookUrl(thumb)
          setState({ status: 'ready', sheets: [] })
        } else {
          setState({ status: 'unavailable' })
        }
      })
      return () => {
        active = false
      }
    }

    const container = viewport.current
    if (!container) return
    setQuickLookUrl(null)
    let active = true
    let client: ViewerClient | undefined
    let fittedWidth = 0
    const resize = new ResizeObserver(([entry]) => {
      const width = entry.target.clientWidth
      const documentViewer = viewer.current
      if (width > 0 && width !== fittedWidth && documentViewer?.state.fit === 'width') {
        fittedWidth = width
        documentViewer.fitWidth()
      }
    })
    const firstFrame = new MutationObserver(() => {
      const documentViewer = viewer.current
      if (!documentViewer || documentViewer.state.status !== 'ready') return
      const first = container.querySelector('[data-page-index="0"], [data-zrimo="spreadsheet-viewport"]')
      if (first?.hasAttribute('data-rendered')) {
        firstFrame.disconnect()
        if (container.firstElementChild) resize.observe(container.firstElementChild)
        setState({ status: 'ready', sheets: documentViewer.getDocumentInfo()?.sheetNames ?? [] })
      } else if (first?.hasAttribute('data-render-error')) {
        unavailable()
      }
    })
    firstFrame.observe(container, {
      subtree: true,
      attributes: true,
      attributeFilter: ['data-rendered', 'data-render-error'],
    })

    function unavailable() {
      firstFrame.disconnect()
      viewer.current = null
      setState({ status: 'unavailable' })
      void client?.destroy().catch(() => {})
    }

    const load = async () => {
      try {
        const [{ createOfficeAdapter, ViewerClient, ViewerError }, url] = await Promise.all([
          import('@zrimo/viewer'),
          host.asset(path),
        ])
        if (!active) return
        client = ViewerClient.create({
          adapters: [createOfficeAdapter()],
          assetBaseUrl: new URL(import.meta.env.MODE === 'agentos' ? './assets/vendor/zrimo/' : './vendor/zrimo/', window.location.href),
        })
        const documentViewer = client.createViewer({ container, layout: 'continuous', fit: 'width' })
        viewer.current = documentViewer
        try {
          await documentViewer.load(url, { fileName })
        } catch (error) {
          if (
            !active ||
            !/\.doc$/i.test(fileName) ||
            !(error instanceof ViewerError) ||
            (error.code !== 'invalid-file' && error.code !== 'fidelity-unsupported')
          )
            throw error
          const converted = await host.legacyWordPreview(path)
          if (!active) return
          if (!converted) throw error
          await documentViewer.load(converted, { fileName: fileName.replace(/\.doc$/i, '.docx') })
        }
      } catch {
        if (active) unavailable()
      }
    }
    void load()
    return () => {
      active = false
      firstFrame.disconnect()
      resize.disconnect()
      viewer.current = null
      void client?.destroy().catch(() => {})
    }
  }, [path])

  if (state.status === 'unavailable') return placeholder()

  const officeBody = (
    <div className="office-preview" aria-label={t('Office Preview', 'Office 预览')}>
      {state.status === 'ready' && state.sheets.length > 1 && (
        <select
          className="office-sheet-picker"
          aria-label={t('Worksheet', '工作表')}
          value={sheet}
          onChange={(event) => {
            const index = event.currentTarget.selectedIndex
            viewer.current?.setSheet(index)
            setSheet(index)
          }}
        >
          {state.sheets.map((name, index) => (
            <option key={index} value={index}>
              {name}
            </option>
          ))}
        </select>
      )}
      {quickLookUrl ? (
        <img className="image-preview" src={quickLookUrl} alt={basename(path)} />
      ) : (
        <>
          <div
            className="office-viewport"
            ref={viewport}
            style={{ visibility: state.status === 'ready' ? 'visible' : 'hidden' }}
          />
          {state.status === 'loading' && <div className="office-placeholder">{placeholder(true)}</div>}
        </>
      )}
    </div>
  )

  return <PreviewScroll enabled={inspector}>{officeBody}</PreviewScroll>
}