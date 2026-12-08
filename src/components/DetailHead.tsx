import { EntryIcon } from '../FileIcon'
import { basename, entryIconPath, isDir, type Entry } from '../workspace'

export function DetailHead({
  path,
  title,
  entry,
}: {
  path: string
  title?: string
  entry?: Entry
}) {
  const iconPath = entry ? entryIconPath(entry) : path
  return (
    <div className="detail-head">
      <div className="detail-icon">
        <EntryIcon path={iconPath} directory={entry ? isDir(entry) : false} />
      </div>
      <h3>{title ?? basename(path)}</h3>
    </div>
  )
}