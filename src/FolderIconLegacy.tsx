/** Filled three-tone folder SVG (pre–Lucide Folder). Swap into `EntryIcon` if reverting. */
export function FolderIconLegacy() {
  return (
    <svg aria-hidden="true" className="file-icon folder folder-legacy" viewBox="0 0 24 24">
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