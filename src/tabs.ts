export interface Tab {
  id: string
  history: string[]
  index: number
  filter: string
  resultNames?: Set<string>
  settings?: boolean
}
export interface Tabs {
  items: Tab[]
  active: string
  closed: Tab[]
}
export const makeTab = (path: string): Tab => ({
  id: (crypto.randomUUID?.() ?? Array.from(crypto.getRandomValues(new Uint8Array(16)), n => n.toString(16).padStart(2, '0')).join('')),
  history: [path],
  index: 0,
  filter: '',
})
export const tabPath = (tab: Tab) => tab.history[tab.index]
export const initialTabs: Tabs = { items: [], active: '', closed: [] }
type Action =
  | { type: 'add'; tab: Tab; after?: string }
  | { type: 'close'; ids: string[]; fallback: Tab }
  | { type: 'select'; id: string }
  | { type: 'allFiles'; id: string }
  | { type: 'reopen' }
  | { type: 'navigate' | 'filter' | 'initialFolder'; id: string; value: string }
  | { type: 'travel'; id: string; step: number }
export function tabsReducer(state: Tabs, a: Action): Tabs {
  if (a.type === 'add') {
    const items = [...state.items],
      i = a.after ? items.findIndex((t) => t.id === a.after) : -1
    items.splice(i < 0 ? items.length : i + 1, 0, a.tab)
    return { ...state, items, active: a.tab.id }
  }
  if (a.type === 'select') return state.items.some((t) => t.id === a.id) ? { ...state, active: a.id } : state
  if (a.type === 'reopen') {
    const last = state.closed[state.closed.length - 1]
    return last
      ? { items: [...state.items, last], active: last.id, closed: state.closed.slice(0, -1) }
      : state
  }
  if (a.type === 'close') {
    const ids = new Set(a.ids),
      items = state.items.filter((t) => !ids.has(t.id)),
      index = state.items.findIndex((t) => t.id === state.active),
      closed = [...state.closed, ...state.items.filter((t) => ids.has(t.id) && !t.settings)].slice(-32)
    if (!items.length) items.push(a.fallback)
    return {
      items,
      active: ids.has(state.active) ? items[Math.min(index, items.length - 1)].id : state.active,
      closed,
    }
  }
  return {
    ...state,
    items: state.items.map((tab) => {
      if (tab.id !== a.id) return tab
      if (a.type === 'allFiles') return { ...tab, resultNames: undefined }
      if (a.type === 'initialFolder') {
        if (
          state.active !== tab.id ||
          state.items.length !== 1 ||
          tab.history.length !== 1 ||
          tab.filter ||
          tab.settings ||
          a.value === tabPath(tab)
        )
          return tab
        return { ...tab, history: [a.value] }
      }
      if (a.type === 'filter') return { ...tab, filter: a.value }
      if (a.type === 'travel')
        return {
          ...tab,
          index: Math.min(tab.history.length - 1, Math.max(0, tab.index + a.step)),
          resultNames: undefined,
          filter: '',
        }
      if (a.type === 'navigate' && a.value !== tabPath(tab))
        return {
          ...tab,
          history: [...tab.history.slice(0, tab.index + 1), a.value],
          index: tab.index + 1,
          resultNames: undefined,
          filter: '',
        }
      return tab
    }),
  }
}
