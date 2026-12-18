export interface Preferences {
  theme: 'system' | 'light' | 'dark'
  language: 'system' | 'zh' | 'en'
  hidden: boolean
  calculateFolderSizes: boolean
  favorites: string[]
  home: string
  leftWidth: number
  rightWidth: number
  foldersCollapsed: boolean
  favoritesCollapsed: boolean
  modelId: string
}
export const defaultPreferences: Preferences = {
  theme: 'system',
  language: 'system',
  hidden: false,
  calculateFolderSizes: false,
  favorites: [],
  home: '',
  leftWidth: 230,
  rightWidth: 300,
  foldersCollapsed: false,
  favoritesCollapsed: false,
  modelId: '',
}
