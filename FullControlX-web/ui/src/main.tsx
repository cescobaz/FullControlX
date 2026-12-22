import { render } from 'preact'
import './app.css'
import { App } from './App'
import hand from '../../../assets/FullControlX-icon-hand-only.svg'

// The favicon, set here because Vite never inlines a <link rel="icon"> of
// index.html, and the server serves that page alone. In JS the SVG is a data
// URL.
const favicon = document.createElement('link')
favicon.rel = 'icon'
favicon.type = 'image/svg+xml'
favicon.href = hand
document.head.append(favicon)

render(<App />, document.getElementById('app')!)
