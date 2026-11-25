import { useRef, useState } from 'react'
import {
  Check,
  ChevronLeft,
  ChevronRight,
  Eye,
  FileSearch,
  FolderInput,
  PanelLeftOpen,
  Pencil,
  Undo2,
  X,
} from 'lucide-react'
import type { FileCard } from './agent'
import { useT } from './i18n'
import { FilePreview } from './Preview'
import { basename, errorMessage, host, parent, sizeText, type Outcome } from './workspace'
import { Tool } from './components/Tool'

const pageSize = 25

function Pages({ page, count, change }: { page: number; count: number; change: (page: number) => void }) {
  const t = useT()
  if (count <= pageSize) return null
  return (
    <div className="agent-file-actions">
      <Tool label={t('Previous page', '上一页')} disabled={!page} onClick={() => change(page - 1)}>
        <ChevronLeft />
      </Tool>
      <span>
        {page * pageSize + 1}–{Math.min((page + 1) * pageSize, count)} / {count}
      </span>
      <Tool
        label={t('Next page', '下一页')}
        disabled={(page + 1) * pageSize >= count}
        onClick={() => change(page + 1)}
      >
        <ChevronRight />
      </Tool>
    </div>
  )
}

export function SearchFilesCard({
  card,
  checked,
  pick,
  show,
}: {
  card: Extract<FileCard, { kind: 'search' }>
  checked: Set<string>
  pick: (paths: string[], checked: boolean) => void
  show: (folder: string, paths: string[]) => void
}) {
  const t = useT()
  const [files, setFiles] = useState(card.files),
    [page, setPage] = useState(0)
  const [more, setMore] = useState(card.files.length === card.limit),
    [loading, setLoading] = useState(false)
  const [preview, setPreview] = useState(''),
    [error, setError] = useState('')
  const nextOffset = useRef(card.offset + card.files.length)
  const pageFiles = files.slice(page * pageSize, (page + 1) * pageSize)
  const allChecked = files.length > 0 && files.every((f) => checked.has(f.path))
  async function loadMore() {
    if (loading) return
    setLoading(true)
    setError('')
    try {
      const result = await host.agent(
        card.root,
        card.cwd,
        'search_files_indexed',
        { ...card.query, folder_path: card.folder, offset: nextOffset.current, limit: card.limit },
        true,
      )
      const data = result.data as { items: typeof files }
      nextOffset.current += data.items.length
      setMore(data.items.length === card.limit)
      setFiles((current) => {
        const known = new Set(current.map((f) => f.path))
        return [...current, ...data.items.filter((f) => !known.has(f.path))]
      })
    } catch (e) {
      setError(errorMessage(e))
    } finally {
      setLoading(false)
    }
  }
  return (
    <section className="agent-file-card" aria-label={t('File search results', '文件搜索结果')}>
      <h3>
        <FileSearch />
        {t('Found files', '找到的文件')}{' '}
        <small>
          {files.length}
          {more ? '＋' : ''}
        </small>
      </h3>
      <div className="agent-card-path" title={card.folder}>
        {card.folder}
      </div>
      {files.length > 0 ? (
        <>
          <label className="agent-choice">
            <input
              type="checkbox"
              checked={allChecked}
              onChange={(e) =>
                pick(
                  files.map((f) => f.path),
                  e.target.checked,
                )
              }
            />
            {t('Select these results', '选择这些结果')}
          </label>
          <div className="agent-file-rows">
            {pageFiles.map((f) => (
              <div className="agent-match" key={f.path}>
                <label>
                  <input
                    type="checkbox"
                    checked={checked.has(f.path)}
                    onChange={(e) => pick([f.path], e.target.checked)}
                  />
                  <span title={f.path}>
                    {f.name}
                    <small>{f.is_directory ? t('Folder', '文件夹') : sizeText(f.size)}</small>
                  </span>
                </label>
                <Tool
                  label={
                    f.is_directory ? t('Show folder in list', '在列表中定位文件夹') : t('Preview', '预览')
                  }
                  onClick={() =>
                    f.is_directory
                      ? show(card.folder, [f.path])
                      : setPreview(preview === f.path ? '' : f.path)
                  }
                >
                  <Eye />
                </Tool>
              </div>
            ))}
          </div>
          <Pages count={files.length} page={page} change={setPage} />
          <button
            className="secondary"
            onClick={() =>
              show(
                card.folder,
                files.map((f) => f.path),
              )
            }
          >
            <PanelLeftOpen />
            {t('Show in file list', '在主列表中查看')}
          </button>
        </>
      ) : (
        <p>{t('No matching files', '没有匹配的文件')}</p>
      )}
      {more && (
        <button className="secondary" disabled={loading} onClick={() => void loadMore()}>
          {loading ? t('Loading…', '加载中…') : t('Load more matches', '加载更多结果')}
        </button>
      )}
      {preview && (
        <div className="agent-inline-preview">
          <div>
            <strong>{basename(preview)}</strong>
            <Tool label={t('Close preview', '关闭预览')} onClick={() => setPreview('')}>
              <X />
            </Tool>
          </div>
          <FilePreview
            key={preview}
            path={preview}
            open={() => void host.openFile(preview).catch((e) => setError(errorMessage(e)))}
          />
        </div>
      )}
      {error && <p role="alert">{error}</p>}
    </section>
  )
}

export function ChangesCard({
  card,
  changed,
}: {
  card: Extract<FileCard, { kind: 'changes' }>
  changed: (out: Outcome) => void
}) {
  const t = useT()
  const [rows, setRows] = useState(card.changes),
    [excluded, setExcluded] = useState(new Set<string>())
  const [page, setPage] = useState(0),
    [running, setRunning] = useState(false)
  const [out, setOut] = useState<Outcome>(),
    [dismissed, setDismissed] = useState(false)
  const [undoResult, setUndoResult] = useState<Outcome>(),
    [error, setError] = useState('')
  const locked = useRef(false)
  const eligible = rows.filter((row) => !row.error && !excluded.has(row.source))
  const results = new Map(out?.items.map((item) => [item.source, item]))
  const finished = !!out || dismissed
  async function perform(action: 'apply' | 'undo' | 'folder') {
    if (locked.current) return
    locked.current = true
    setRunning(true)
    setError('')
    try {
      if (action === 'folder') {
        const folder = await host.pick(true)
        if (!folder) return
        const result = await host.agent(
          card.root,
          card.cwd,
          'preview_file_changes',
          { source_paths: rows.map((r) => r.source), destination_folder: folder },
          true,
        )
        setRows(result.changes as typeof rows)
        return
      }
      if (action === 'undo') {
        const id = undoResult ? undoResult.undoId : out?.undoId
        if (!id) return
        const result = await host.undoBatch(id)
        setUndoResult(result)
        changed(result)
      } else {
        const result = await host.applyChanges(eligible)
        setOut(result)
        changed(result)
      }
    } catch (e) {
      setError(errorMessage(e))
    } finally {
      locked.current = false
      setRunning(false)
    }
  }
  const undoId = undoResult ? undoResult.undoId : out?.undoId
  const errors = (undoResult ?? out)?.errors.join('\n')
  const conflicts: Record<string, string> = {
    'Destination already exists': t('Destination already exists', '目标位置已有同名项目'),
    'Already at destination': t('Already at destination', '已在目标位置'),
    'Duplicate source or destination in this batch': t(
      'Duplicate source or destination in this batch',
      '这批改动中有重复的来源或目标',
    ),
    'Cannot move a folder inside itself': t('Cannot move a folder inside itself', '不能将目录移入自身'),
    'File or destination changed since preview': t(
      'File or destination changed since preview',
      '预览后文件或目标位置已改变',
    ),
  }
  return (
    <section className="agent-file-card" aria-label={t('Review file changes', '核对文件改动')}>
      <h3>
        {card.moving ? <FolderInput /> : <Pencil />}
        {card.moving ? t('Review move', '核对移动') : t('Review rename', '核对改名')}{' '}
        <small>{rows.length}</small>
      </h3>
      <div className="agent-file-rows">
        {rows.slice(page * pageSize, (page + 1) * pageSize).map((row, i) => {
          const item = results.get(row.source)
          const detail = row.error || item?.error
          return (
            <label
              className="agent-plan-row"
              key={page * pageSize + i}
              title={row.source + ' → ' + row.destination}
            >
              <input
                type="checkbox"
                disabled={!!row.error || finished || running}
                checked={!row.error && !excluded.has(row.source)}
                onChange={(e) =>
                  setExcluded((old) => {
                    const next = new Set(old)
                    if (e.target.checked) next.delete(row.source)
                    else next.add(row.source)
                    return next
                  })
                }
              />
              <span>
                <span>{card.moving ? row.source : basename(row.source)}</span>
                {!card.moving && parent(row.source) !== card.cwd && <small>{parent(row.source)}</small>}
                <strong>→ {card.moving ? row.destination : basename(row.destination)}</strong>
                {detail && <small className="agent-conflict">{conflicts[detail] ?? detail}</small>}
                {out && (
                  <small>
                    {item
                      ? item.error
                        ? t('Failed', '失败')
                        : t('Applied', '已执行')
                      : t('Skipped', '已跳过')}
                  </small>
                )}
              </span>
            </label>
          )
        })}
      </div>
      <Pages count={rows.length} page={page} change={setPage} />
      {!finished && (
        <div className="agent-file-actions">
          {card.moving && (
            <button className="secondary" disabled={running} onClick={() => void perform('folder')}>
              {t('Change folder…', '更改目标…')}
            </button>
          )}
          <button className="secondary" disabled={running} onClick={() => setDismissed(true)}>
            {t('Dismiss', '放弃')}
          </button>
          <button
            className="primary"
            disabled={running || !eligible.length}
            onClick={() => void perform('apply')}
          >
            <Check />
            {t('Apply', '执行')} {eligible.length}
          </button>
        </div>
      )}
      {dismissed && <p>{t('Dismissed', '已放弃')}</p>}
      {out && (
        <p role="status">
          {t('Applied', '已执行')} {out.items.filter((i) => !i.error).length} · {t('Skipped', '已跳过')}{' '}
          {rows.length - out.items.length} · {t('Failed', '失败')} {out.items.filter((i) => i.error).length}
        </p>
      )}
      {undoId && (
        <button className="secondary" disabled={running} onClick={() => void perform('undo')}>
          <Undo2 />
          {t('Undo this batch', '撤销这批改动')}
        </button>
      )}
      {undoResult && !undoResult.errors.length && <p role="status">{t('Changes undone', '已撤销改动')}</p>}
      {(error || errors) && (
        <p className="agent-conflict" role="alert">
          {error || errors}
        </p>
      )}
    </section>
  )
}
