import { LoaderCircle } from 'lucide-react'
import { EntryIcon } from '../FileIcon'
import { useT } from '../i18n'
import { basename } from '../workspace'

export function PreviewPlaceholder({ path, loading = false }: { path: string; loading?: boolean }) {
  const t = useT()
  return (
    <div className="preview-message preview-placeholder">
      <EntryIcon path={path} />
      <strong>{basename(path)}</strong>
      {loading && (
        <span className="preview-loading" role="status">
          <LoaderCircle className="spin" aria-hidden="true" />
          {t('Loading preview…', '正在加载预览…')}
        </span>
      )}
    </div>
  )
}
