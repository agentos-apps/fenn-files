import { useEffect, useState } from 'react'
import { Folder, Info, MousePointer2 } from 'lucide-react'
import { useT } from './i18n'
import { DetailHead } from './components/DetailHead'
import { FilePreview } from './Preview'
import {
  basename,
  entryIconPath,
  errorMessage,
  host,
  isAlias,
  isDir,
  isShellLink,
  isShortcut,
  join,
  sizeText,
  type Entry,
} from './workspace'

export function Details({
  mode,
  cwd,
  selection,
  clipboard,
  revision,
}: {
  mode: 'preview' | 'property'
  cwd: string
  selection: Entry[]
  clipboard: { paths: string[]; cut: boolean }
  revision: number
}) {
  const t = useT(),
    single = selection.length === 1 ? selection[0] : null,
    path = single ? join(cwd, single[0]) : cwd
  const [folder, setFolder] = useState<{ folders: number; files: number; sample: string[] } | null>(null),
    [error, setError] = useState('')
  const [linkTarget, setLinkTarget] = useState<string | null | undefined>(undefined)
  const [bytes, setBytes] = useState<number | null | undefined>()
  useEffect(() => {
    if (mode !== 'property') return
    if (selection.length && selection.every((r) => !isDir(r))) {
      setBytes(selection.reduce((n, r) => n + r[2], 0))
      return
    }
    let active = true
    setBytes(undefined)
    const paths = selection.length ? selection.map((r) => join(cwd, r[0])) : [cwd]
    void host
      .measure(paths)
      .then((v) => {
        if (active) setBytes(v)
      })
      .catch(() => {
        if (active) setBytes(null)
      })
    return () => {
      active = false
      void host.measure([]).catch(() => {})
    }
  }, [mode, cwd, selection, revision])
  const measured = bytes === undefined ? '…' : bytes === null ? '—' : sizeText(bytes)
  const [current, setCurrent] = useState<Entry | null>(null)
  useEffect(() => {
    if (mode !== 'property' || !single || !isShellLink(single)) {
      setLinkTarget(undefined)
      return
    }
    let active = true
    setLinkTarget(undefined)
    void host
      .resolve(cwd, single[0])
      .then((r) => {
        if (active) setLinkTarget(r.path)
      })
      .catch(() => {
        if (active) setLinkTarget(null)
      })
    return () => {
      active = false
    }
  }, [mode, cwd, single?.[0], single?.[1], revision])
  useEffect(() => {
    let active = true
    setFolder(null)
    setError('')
    setCurrent(null)
    if (!single && mode === 'property' && selection.length === 0)
      void host
        .stat(cwd)
        .then((r) => {
          if (active) setCurrent(r)
        })
        .catch((e) => {
          if (active) setError(errorMessage(e))
        })
    if (single && isDir(single) && !isShellLink(single) && mode === 'preview')
      void host
        .folderInfo(path)
        .then((r) => {
          if (active) setFolder(r.unavailable ? null : r)
        })
        .catch(() => {
          if (active) setFolder(null)
        })
    return () => {
      active = false
    }
  }, [path, mode, single?.[4], revision, selection.length, cwd])

  if (mode === 'preview' && (!single || selection.length > 1))
    return (
      <div className="empty-state inspector-empty">
        <MousePointer2 />
        <strong>{t('Select a File to Preview', '选择一个文件以预览')}</strong>
      </div>
    )
  if (mode === 'preview' && single && !isDir(single) && !isShellLink(single))
    return (
      <FilePreview key={path + single[4] + ':' + revision} path={path} entry={single} codeViewer inspector />
    )

  const row = single ?? current,
    multiple = selection.length > 1

  const entryKind = (e: Entry) =>
    isAlias(e)
      ? t('Alias', '替身')
      : isShortcut(e)
        ? t('Shortcut', '快捷方式')
        : (e[1] & 2) !== 0
          ? t('Symbolic Link', '符号链接')
          : isDir(e)
            ? t('Folder', '文件夹')
            : entryIconPath(e).includes('.')
              ? entryIconPath(e).split('.').pop()!.toUpperCase() + ' ' + t('File', '文件')
              : t('File', '文件')

  const pairs: [string, string][] = []
  if (mode === 'property') {
    pairs.push([t('Location', '位置'), path])
    if (multiple) {
      pairs.push(
        [t('Folders', '文件夹'), String(selection.filter(isDir).length)],
        [t('Files', '文件'), String(selection.filter((r) => !isDir(r)).length)],
        [t('Total File Size', '文件总大小'), measured],
      )
    } else if (row) {
      pairs.push(
        [t('Kind', '类型'), entryKind(row)],
        ...(isShellLink(row)
          ? [[t('Target', '目标'), linkTarget === undefined ? '…' : linkTarget ?? '—'] as [string, string]]
          : []),
        [t('Size', '大小'), isDir(row) ? measured : sizeText(row[2])],
        [t('Created', '创建时间'), row[3] ? new Date(row[3]).toLocaleString() : '—'],
        [t('Modified', '修改时间'), row[4] ? new Date(row[4]).toLocaleString() : '—'],
      )
      if (!selection.length || clipboard.paths.includes(path))
        pairs.push([
          t('Clipboard', '剪贴板'),
          !clipboard.paths.length ? '—' : clipboard.cut ? t('Cut', '已剪切') : t('Copied', '已复制'),
        ])
    }
  }

  const title = multiple ? t(selection.length + ' items', selection.length + ' 个项目') : basename(path)

  return (
    <div className="details">
      {multiple ? (
        <div className="detail-head">
          <div className="detail-icon">
            <Info />
          </div>
          <h3>{title}</h3>
        </div>
      ) : (
        <DetailHead path={path} title={title} entry={row ?? undefined} />
      )}
      {error && <p className="error">{error}</p>}
      {pairs.length > 0 && (
        <dl>
          {pairs.map(([k, v]) => (
            <div key={k}>
              <dt>{k}</dt>
              <dd>{v}</dd>
            </div>
          ))}
        </dl>
      )}
      {folder && (
        <>
          <p>
            {t(
              `${folder.folders} folders · ${folder.files} files`,
              `${folder.folders} 个文件夹 · ${folder.files} 个文件`,
            )}
          </p>
          {folder.sample.map((n) => (
            <div key={n} className="sample">
              <Folder size={13} />
              {n}
            </div>
          ))}
        </>
      )}
    </div>
  )
}