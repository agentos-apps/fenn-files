import { useEffect, useMemo, useState, type CSSProperties } from 'react'
import { writeText } from '@tauri-apps/plugin-clipboard-manager'
import { Check, Copy, WrapText } from 'lucide-react'
import { PreviewPlaceholder } from './components/PreviewPlaceholder'
import { PreviewScroll } from './components/PreviewScroll'
import type { PreviewContext } from './previewKind'
import { useT } from './i18n'
import { basename, host } from './workspace'

const languages = [
  [/\.(js|mjs|cjs|jsx)$/, 'javascript', 'JavaScript'],
  [/\.(ts|mts|cts|tsx)$/, 'typescript', 'TypeScript'],
  [/\.(py|pyw)$/, 'python', 'Python'],
  [/\.rs$/, 'rust', 'Rust'],
  [/\.go$/, 'go', 'Go'],
  [/\.java$/, 'java', 'Java'],
  [/\.(kt|kts)$/, 'kotlin', 'Kotlin'],
  [/\.c$/, 'c', 'C'],
  [/\.(cc|cpp|cxx|h|hh|hpp|hxx)$/, 'cpp', 'C / C++'],
  [/\.cs$/, 'csharp', 'C#'],
  [/\.(m|mm)$/, 'objectivec', 'Objective-C'],
  [/\.swift$/, 'swift', 'Swift'],
  [/\.dart$/, 'dart', 'Dart'],
  [/\.rb$/, 'ruby', 'Ruby'],
  [/\.php$/, 'php', 'PHP'],
  [/\.lua$/, 'lua', 'Lua'],
  [/(\.(sh|bash|zsh)$|^\.(bashrc|bash_profile|zshrc|zprofile)$)/, 'bash', 'Shell'],
  [/\.sql$/, 'sql', 'SQL'],
  [/\.html?$/, 'xml', 'HTML'],
  [/\.xml$/, 'xml', 'XML'],
  [/\.vue$/, 'xml', 'Vue'],
  [/\.svelte$/, 'xml', 'Svelte'],
  [/\.css$/, 'css', 'CSS'],
  [/\.(scss|sass)$/, 'scss', 'Sass'],
  [/\.less$/, 'less', 'Less'],
  [/\.json$/, 'json', 'JSON'],
  [/\.ya?ml$/, 'yaml', 'YAML'],
  [/\.toml$/, 'ini', 'TOML'],
  [/\.ini$/, 'ini', 'INI'],
  [/^\.env(?:\..+)?$/, 'ini', '.env'],
  [/^\.(gitignore|dockerignore|gitattributes)$/, 'plaintext', 'Patterns'],
  [/^dockerfile(?:\..+)?$|\.dockerfile$/, 'dockerfile', 'Dockerfile'],
  [/^(gnu)?makefile$|\.mk$/, 'makefile', 'Makefile'],
  [/^cmakelists\.txt$|\.cmake$/, 'cmake', 'CMake'],
  [/\.(diff|patch)$/, 'diff', 'Diff'],
] as const

export function codeLanguage(path: string) {
  const name = basename(path).toLowerCase()
  return languages.find(([pattern]) => pattern.test(name))
}

const maxLines = 5000
const maxHighlightLength = 120000

export function CodePreview({
  path,
  language: [, grammar, label],
  inspector = false,
  entry,
}: PreviewContext & { language: NonNullable<ReturnType<typeof codeLanguage>> }) {
  const t = useT()
  const [source, setSource] = useState<{ text: string; truncated: boolean } | null>(null)
  const [loading, setLoading] = useState(true)
  const [highlighted, setHighlighted] = useState<string[] | null>(null)
  const [wrap, setWrap] = useState(false)
  const [copyState, setCopyState] = useState<'copied' | 'error' | null>(null)

  useEffect(() => {
    let active = true
    setLoading(true)
    void host
      .readText(path)
      .then(({ content, truncated }) => {
        if (!active) return
        let lineCount = 1
        for (const newline of content.matchAll(/\r\n?|\n/g)) {
          if (lineCount++ !== maxLines) continue
          setSource({ text: content.slice(0, newline.index), truncated: true })
          return
        }
        setSource({ text: content, truncated })
      })
      .catch(() => {
        if (active) setSource(null)
      })
      .finally(() => {
        if (active) setLoading(false)
      })
    return () => {
      active = false
    }
  }, [path])

  const lines = useMemo(() => source?.text.split(/\r\n?|\n/) ?? [], [source])
  useEffect(() => {
    if (!source || source.text.length > maxHighlightLength || grammar === 'plaintext') return
    let active = true
    void import('./highlight')
      .then(({ highlightLines }) => {
        if (active) setHighlighted(highlightLines(grammar, lines.join('\n')))
      })
      .catch(() => {})
    return () => {
      active = false
    }
  }, [grammar, lines, source])

  if (!source) return <PreviewPlaceholder path={path} loading={loading} inspector={inspector} entry={entry} />

  function copy() {
    if (!source) return
    setCopyState(null)
    void writeText(source.text).then(() => setCopyState('copied'), () => setCopyState('error'))
  }

  const pane = (
    <section className="code-preview">
      <div className="code-preview-toolbar">
        <span>{label === 'Patterns' ? t('Patterns', '匹配规则') : label}</span>
        <button type="button" aria-pressed={wrap} onClick={() => setWrap(!wrap)}>
          <WrapText aria-hidden="true" />
          {t('Wrap lines', '自动换行')}
        </button>
        <button type="button" onClick={copy} disabled={!source.text}>
          {copyState === 'copied' ? <Check aria-hidden="true" /> : <Copy aria-hidden="true" />}
          {t('Copy', '复制')}
        </button>
      </div>
      <div
        className={'code-preview-scroll' + (wrap ? ' wrap' : '')}
        tabIndex={0}
        role="region"
        aria-label={t('Source code', '源代码')}
        onKeyDown={(event) => {
          if (!(event.metaKey || event.ctrlKey) || event.key.toLowerCase() !== 'a') return
          const code = event.currentTarget.querySelector('code')
          const selection = window.getSelection()
          if (!code || !selection) return
          event.preventDefault()
          selection.selectAllChildren(code)
        }}
      >
        <pre className="code-preview-lines" style={{ '--line-digits': String(lines.length).length } as CSSProperties}>
          <code>
            {lines.map((line, index) => (
              <span className="code-preview-line" key={index}>
                <span className="code-preview-number" data-line={index + 1} aria-hidden="true" />
                {highlighted ? <span dangerouslySetInnerHTML={{ __html: highlighted[index] }} /> : <span>{line}</span>}
              </span>
            ))}
          </code>
        </pre>
      </div>
      {source.truncated && <div className="code-preview-note">{t('Showing the start of the file.', '仅显示文件开头。')}</div>}
      <span role="status" className={copyState === 'error' ? 'code-preview-note' : 'sr-only'}>
        {copyState === 'copied' ? t('Copied', '已复制') : copyState === 'error' ? t('Could not copy.', '复制失败。') : ''}
      </span>
    </section>
  )
  return <PreviewScroll enabled={inspector}>{pane}</PreviewScroll>
}