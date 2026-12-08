import type { ReactNode } from 'react'

export function PreviewScroll({ enabled, children }: { enabled?: boolean; children: ReactNode }) {
  return enabled ? <div className="preview-scroll">{children}</div> : children
}