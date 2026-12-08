import { createRoot } from 'react-dom/client'
import App from './App'
import './styles.css'

const root = createRoot(document.getElementById('root')!)
if (import.meta.env.MODE === 'agentos' && /^(open|pick|directory|folder|pick-directory|pick-folder|save)$/.test(new URLSearchParams(location.search).get('mode') || new URLSearchParams(location.search).get('picker') || '')) {
  void import('./agentos/Picker').then(({ default: Picker }) => root.render(<Picker />))
} else root.render(<App />)
