import hljs from 'highlight.js/lib/common'
import dart from 'highlight.js/lib/languages/dart'
import kotlin from 'highlight.js/lib/languages/kotlin'
import swift from 'highlight.js/lib/languages/swift'
import scss from 'highlight.js/lib/languages/scss'
hljs.registerLanguage('dart', dart)
hljs.registerLanguage('kotlin', kotlin)
hljs.registerLanguage('swift', swift)
hljs.registerLanguage('scss', scss)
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
export function highlight(ext: string, text: string) {
  const language = aliases[ext] ?? ext
  return hljs.getLanguage(language) ? hljs.highlight(text, { language, ignoreIllegals: true }).value : ''
}
