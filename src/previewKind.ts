import { basename, isImage, type Entry } from './workspace'
import { isAudio, isInstallerPackage, isText, isVideo } from './FileIcon'

export type PreviewContext = { path: string; inspector?: boolean; entry?: Entry }

export const isOfficePath = (path: string) => /\.(doc[xm]?|xls[xm]?|ppt[xm]?|ppsx)$/i.test(basename(path))

export type StandardPreviewKind = 'none' | 'image' | 'audio' | 'video' | 'pdf' | 'zip' | 'text' | 'thumbnail'

export function standardPreviewKind(path: string): StandardPreviewKind {
  if (isInstallerPackage(path)) return 'none'
  if (isImage(path)) return 'image'
  if (isAudio(path)) return 'audio'
  if (isVideo(path)) return 'video'
  if (/\.pdf$/i.test(path)) return 'pdf'
  if (/\.zip$/i.test(basename(path))) return 'zip'
  if (isText(path)) return 'text'
  if (/\.(pages|numbers|key)$/i.test(basename(path))) return 'thumbnail'
  return 'none'
}