import { LoaderCircle } from 'lucide-react'
import { EntryIcon } from '../FileIcon'
import { useT } from '../i18n'
import type { PreviewContext } from '../previewKind'
import { basename } from '../workspace'
import { DetailHead } from './DetailHead'

export function PreviewPlaceholder({
  path,
  loading = false,
  inspector = false,
  entry,
}: PreviewContext & { loading?: boolean }) {
  const t = useT()
  const status = loading && (
    <span className={inspector ? 'detail-placeholder-status' : 'preview-loading'} role="status">
      <LoaderCircle className="spin" aria-hidden="true" />
      {t('Loading preview…', '正在加载预览…')}
    </span>
  )
  if (inspector) {
    return (
      <div className="details">
        <DetailHead path={path} entry={entry} />
        {status}
      </div>
    )
  }
  return (
    <div className="preview-message preview-placeholder">
      <EntryIcon path={path} />
      <strong>{basename(path)}</strong>
      {status}
    </div>
  )
}