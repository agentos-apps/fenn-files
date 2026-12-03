import { useEffect, useState } from 'react'
import { Folder, Info, MousePointer2 } from 'lucide-react'
import { useT } from './i18n'
import { EntryIcon } from './FileIcon'
import { FilePreview } from './Preview'
import { basename, errorMessage, host, isDir, join, sizeText, type Entry } from './workspace'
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
    if (single && isDir(single) && mode === 'preview')
      void host
        .folderInfo(path)
        .then((r) => {
          if (active) setFolder(r)
        })
        .catch((e) => {
          if (active) setError(errorMessage(e))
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
  if (mode === 'preview' && single && !isDir(single))
    return (
      <div className="preview-scroll">
        <FilePreview
          key={path + single[4] + ':' + revision}
          path={path}
          open={() => void host.openFile(path).catch((e) => setError(errorMessage(e)))}
        />
        {error && <p>{error}</p>}
      </div>
    )
  const row = single ?? current,
    multiple = selection.length > 1
  const type = (e: Entry) =>
    e[1] >= 2
      ? t('Symbolic Link', '符号链接')
      : isDir(e)
        ? t('Folder', '文件夹')
        : e[0].includes('.')
          ? e[0].split('.').pop()!.toUpperCase() + ' ' + t('File', '文件')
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
        [t('Kind', '类型'), type(row)],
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
  return (
    <div className="details">
      <div className="detail-icon">
        {multiple ? <Info /> : <EntryIcon path={path} directory={!row || isDir(row)} />}
      </div>
      <h3>{multiple ? t(selection.length + ' items', selection.length + ' 个项目') : basename(path)}</h3>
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
