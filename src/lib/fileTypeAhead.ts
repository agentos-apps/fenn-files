import type { Entry } from '../workspace'

export class FileTypeAhead {
  private prefix = ''
  private lastKeyTime = 0

  reset() {
    this.prefix = ''
  }

  match(event: KeyboardEvent, rows: readonly Entry[]) {
    if (event.repeat || event.key === 'Shift') return
    if (!rows.length || event.metaKey || event.ctrlKey || event.altKey || !/^\S$/u.test(event.key)) {
      this.reset()
      return
    }

    if (event.timeStamp - this.lastKeyTime >= 1000) this.reset()
    this.lastKeyTime = event.timeStamp
    this.prefix += event.key.toLowerCase()
    return rows.find(([name]) => name.toLowerCase().startsWith(this.prefix))
  }
}
