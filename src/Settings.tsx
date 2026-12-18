import type { ReactNode } from 'react'
import { ChevronDown, FolderOpen, Globe2, Moon, Settings2 } from 'lucide-react'
import type { Menu } from './components/Overlays'
import { useT } from './i18n'
import { host, type Startup } from './workspace'
import type { Preferences } from './preferences'
export function Settings({
  prefs,
  set,
  start,
  menu,
  setMenu,
  fail,
}: {
  prefs: Preferences
  set: (v: Partial<Preferences>) => void
  start: Startup
  menu: Menu | null
  setMenu: (menu: Menu | null) => void
  fail: (e: unknown) => void
}) {
  const t = useT()
  const followSystem = t('Follow System', '跟随系统')
  function choice<K extends 'theme' | 'language'>(
    key: K,
    label: string,
    icon: ReactNode,
    options: [Preferences[K], string][],
  ) {
    const id = `settings-${key}-menu`
    const expanded = menu !== null && 'anchor' in menu && menu.id === id
    const current = options.find(([value]) => value === prefs[key])?.[1]
    function show(anchor: HTMLButtonElement) {
      setMenu({
        id,
        label,
        anchor,
        items: options.map(([value, text]) => ({
          label: text,
          checked: value === prefs[key],
          run: () => set({ [key]: value }),
        })),
      })
    }
    return (
      <div className="setting">
        <div id={`settings-${key}-label`}>
          {icon}
          {label}
        </div>
        <button
          type="button"
          className="secondary settings-choice"
          aria-labelledby={`settings-${key}-label settings-${key}-value`}
          aria-haspopup="menu"
          aria-expanded={expanded}
          aria-controls={expanded ? id : undefined}
          onClick={(e) => (expanded ? setMenu(null) : show(e.currentTarget))}
          onKeyDown={(e) => {
            if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
              e.preventDefault()
              show(e.currentTarget)
            }
          }}
        >
          <span id={`settings-${key}-value`}>{current}</span>
          <ChevronDown aria-hidden="true" />
        </button>
      </div>
    )
  }
  return (
    <main className="settings-page">
      <div className="settings-inner">
        <div className="heading-icon">
          <Settings2 />
        </div>
        <h1>{t('Settings', '设置')}</h1>
        <section>
          <h2>{t('Appearance', '外观')}</h2>
          {choice('theme', t('Theme', '主题'), <Moon />, [
            ['system', followSystem],
            ['light', t('Light', '浅色')],
            ['dark', t('Dark', '深色')],
          ])}
          {choice('language', t('Language', '语言'), <Globe2 />, [
            ['system', followSystem],
            ['zh', '简体中文'],
            ['en', 'English'],
          ])}
        </section>
        <section>
          <h2>{t('File Browsing', '文件浏览')}</h2>
          <div className="setting">
            <div>
              <FolderOpen />
              {t('Startup Folder', '启动目录')}
            </div>
            <button
              className="secondary truncate"
              title={prefs.home || start.home}
              onClick={() =>
                void host
                  .pick(true)
                  .then((path) => {
                    if (path) set({ home: path })
                  })
                  .catch(fail)
              }
            >
              {prefs.home || start.home}
            </button>
          </div>
          <label className="setting">
            {t('Show Hidden Files', '显示隐藏文件')}
            <input
              type="checkbox"
              checked={prefs.hidden}
              onChange={(e) => set({ hidden: e.target.checked })}
            />
          </label>
          <label className="setting">
            {t('Calculate All Sizes', '计算所有大小')}
            <input
              type="checkbox"
              checked={prefs.calculateFolderSizes}
              onChange={(e) => set({ calculateFolderSizes: e.target.checked })}
            />
          </label>
        </section>
        <section>
          <h2>{t('Nearby Transfer', '附近传输')}</h2>
          <div className="setting">
            {t(
              'Manage discovery and incoming files in AgentOS Desktop.',
              '请在 AgentOS Desktop 中管理附近发现和文件接收。',
            )}
          </div>
        </section>
      </div>
    </main>
  )
}
