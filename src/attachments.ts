import { basename, host } from './workspace'
export interface Attachment {
  name: string
  url: string
}
export async function imageAttachment(path: string): Promise<Attachment> {
  const response = await fetch(await host.asset(path))
  if (!response.ok) throw new Error('Could not read image')
  const blob = await response.blob()
  if (blob.size > 10 * 1024 * 1024) throw new Error('Images must be smaller than 10 MB')
  const url = await new Promise<string>((resolve, reject) => {
    const reader = new FileReader()
    reader.onload = () => resolve(String(reader.result))
    reader.onerror = reject
    reader.readAsDataURL(blob)
  })
  return { name: basename(path), url }
}
