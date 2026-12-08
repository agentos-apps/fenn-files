import {
  AppWindow,
  Braces,
  File,
  FileArchive,
  FileCode2,
  FileImage,
  FileMusic,
  FileSpreadsheet,
  FileText,
  FileVideo,
  Package,
  Presentation,
} from 'lucide-react'
import { isImage } from './workspace'
export const isAudio = (p: string) => /\.(mp3|m4a|aac|ogg|opus|wav|flac|aiff)$/i.test(p)
export const isVideo = (p: string) => /\.(mp4|m4v|mov|webm|mkv|avi|ogv|wmv)$/i.test(p)
export const isInstallerPackage = (p: string) => /\.(dmg|pkg|msi|exe|deb|rpm|apk|ipa)$/i.test(p)
export const isText = (p: string) =>
  /\.(txt|md|markdown|csv|tsv|log|json|ya?ml|toml|xml|ini|conf|env|css|s?css|less|html?|jsx?|tsx?|mjs|cjs|c|cc|cpp|h|hpp|m|mm|swift|dart|rs|py|go|java|kt|sh|zsh|bash|rb|php|sql|vue|svelte|lock|gitignore)$/i.test(
    p,
  ) || /^(readme|license|dockerfile|makefile)$/i.test(p.split(/[\\/]/).pop() ?? '')
export function EntryIcon({ path, directory = false }: { path: string; directory?: boolean }) {
  const isApplication = /\.app$/i.test(path)
  if (directory && !isApplication) {
    return (
      <svg aria-hidden="true" className="file-icon folder" viewBox="0 0 24 24">
        <path
          fill="var(--folder-back)"
          d="M4 4h4.1a1.5 1.5 0 0 1 1.1.5l1.4 1.5H20a1.5 1.5 0 0 1 1.5 1.5v9H2.5v-11A1.5 1.5 0 0 1 4 4Z"
        />
        <path fill="var(--folder-edge)" d="M4.4 8.35h15.2a1 1 0 0 1 1 1v2H3.4v-2a1 1 0 0 1 1-1Z" />
        <path
          fill="var(--folder-front)"
          d="M2.7 9.55h18.6a1.4 1.4 0 0 1 1.38 1.68l-1.54 8.33a1.5 1.5 0 0 1-1.48 1.24H4.34a1.5 1.5 0 0 1-1.48-1.24l-1.54-8.33A1.4 1.4 0 0 1 2.7 9.55Z"
        />
      </svg>
    )
  }
  let Icon = File,
    color = 'generic'
  if (isImage(path)) {
    Icon = FileImage
    color = 'image'
  } else if (isAudio(path)) {
    Icon = FileMusic
    color = 'audio'
  } else if (isVideo(path)) {
    Icon = FileVideo
    color = 'video'
  } else if (/\.(zip|gz|tar|rar|7z|bz2)$/i.test(path)) {
    Icon = FileArchive
    color = 'archive'
  } else if (/\.(csv|xls[xm]?|numbers|tsv)$/i.test(path)) {
    Icon = FileSpreadsheet
    color = 'sheet'
  } else if (/\.(ppt[xm]?|pps[xm]?|key)$/i.test(path)) {
    Icon = Presentation
    color = 'slides'
  } else if (/\.(json|ya?ml|toml)$/i.test(path)) {
    Icon = Braces
    color = 'code'
  } else if (/\.(tsx?|jsx?|c|cpp|swift|rs|py|dart|html|css|go|java|sh)$/i.test(path)) {
    Icon = FileCode2
    color = 'code'
  } else if (/\.(pdf|doc[xm]?|txt|rtf|md|pages)$/i.test(path)) {
    Icon = FileText
    color = /\.pdf$/i.test(path) ? 'pdf' : 'text'
  } else if (isInstallerPackage(path)) {
    Icon = Package
    color = 'package'
  }
  if (isApplication) {
    Icon = AppWindow
    color = 'code'
  }
  return <Icon aria-hidden="true" className={'file-icon ' + color} strokeWidth={1.65} />
}
