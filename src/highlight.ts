import hljs from 'highlight.js/lib/common'
import dart from 'highlight.js/lib/languages/dart'
import kotlin from 'highlight.js/lib/languages/kotlin'
import swift from 'highlight.js/lib/languages/swift'
import scss from 'highlight.js/lib/languages/scss'
import dockerfile from 'highlight.js/lib/languages/dockerfile'
import cmake from 'highlight.js/lib/languages/cmake'
hljs.registerLanguage('dart', dart)
hljs.registerLanguage('kotlin', kotlin)
hljs.registerLanguage('swift', swift)
hljs.registerLanguage('scss', scss)
hljs.registerLanguage('dockerfile', dockerfile)
hljs.registerLanguage('cmake', cmake)
const aliases: Record<string, string> = {
  jsx: 'javascript',
  mjs: 'javascript',
  cjs: 'javascript',
  tsx: 'typescript',
  toml: 'ini',
  env: 'ini',
  zsh: 'bash',
  sh: 'bash',
  mm: 'objectivec',
  m: 'objectivec',
  vue: 'xml',
  svelte: 'xml',
  md: 'markdown',
  kt: 'kotlin',
  rs: 'rust',
  h: 'cpp',
  hpp: 'cpp',
  cc: 'cpp',
}

export function highlightLines(grammar: string, text: string) {
  const html = highlight(grammar, text)
  if (!html) return null
  const openSpans: string[] = []
  return html.split('\n').map((line) => {
    // Highlight.js can keep a token open across newlines, such as a block comment.
    const opening = openSpans.join('')
    for (const [tag] of line.matchAll(/<span class="[^"]+">|<\/span>/g)) {
      if (tag === '</span>') openSpans.pop()
      else openSpans.push(tag)
    }
    return opening + line + '</span>'.repeat(openSpans.length)
  })
}
export function highlight(ext: string, text: string) {
  const language = aliases[ext] ?? ext
  return hljs.getLanguage(language) ? hljs.highlight(text, { language, ignoreIllegals: true }).value : ''
}
