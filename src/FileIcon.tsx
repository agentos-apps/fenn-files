import {
  AppWindow,
  Archive,
  Braces,
  File,
  FileCode2,
  FileImage,
  FileMusic,
  FileSpreadsheet,
  FileText,
  FileVideo,
  Folder,
  Package,
} from 'lucide-react'
import { isImage } from './workspace'
export const isAudio = (p: string) => /\.(mp3|m4a|aac|ogg|opus|wav|flac|aiff)$/i.test(p)
export const isVideo = (p: string) => /\.(mp4|m4v|mov|webm|mkv|avi|ogv)$/i.test(p)
export const isText = (p: string) =>
  /\.(txt|md|markdown|csv|tsv|log|json|ya?ml|toml|xml|ini|conf|env|css|s?css|less|html?|jsx?|tsx?|mjs|cjs|c|cc|cpp|h|hpp|m|mm|swift|dart|rs|py|go|java|kt|sh|zsh|bash|rb|php|sql|vue|svelte|lock|gitignore)$/i.test(
    p,
  ) || /^(readme|license|dockerfile|makefile)$/i.test(p.split(/[\\/]/).pop() ?? '')
export function EntryIcon({ path, directory = false }: { path: string; directory?: boolean }) {
  let Icon = File,
    color = 'generic'
  if (directory) {
    Icon = Folder
    color = 'folder'
  } else if (isImage(path)) {
    Icon = FileImage
    color = 'image'
  } else if (isAudio(path)) {
    Icon = FileMusic
    color = 'audio'
  } else if (isVideo(path)) {
    Icon = FileVideo
    color = 'video'
  } else if (/\.(zip|gz|tar|rar|7z|bz2)$/i.test(path)) {
    Icon = Archive
    color = 'archive'
  } else if (/\.(csv|xlsx?|numbers|tsv)$/i.test(path)) {
    Icon = FileSpreadsheet
    color = 'sheet'
  } else if (/\.(json|ya?ml|toml)$/i.test(path)) {
    Icon = Braces
    color = 'code'
  } else if (/\.(tsx?|jsx?|c|cpp|swift|rs|py|dart|html|css|go|java|sh)$/i.test(path)) {
    Icon = FileCode2
    color = 'code'
  } else if (/\.(pdf|docx?|txt|rtf|md|pages)$/i.test(path)) {
    Icon = FileText
    color = /\.pdf$/i.test(path) ? 'pdf' : 'text'
  } else if (/\.(dmg|pkg|msi|exe)$/i.test(path)) {
    Icon = Package
    color = 'package'
  }
  if (/\.app$/i.test(path)) {
    Icon = AppWindow
    color = 'code'
  }
  return <Icon aria-hidden="true" className={'file-icon ' + color} strokeWidth={1.65} />
}
