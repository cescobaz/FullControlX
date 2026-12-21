import { useEffect, useState } from 'preact/hooks'
import { type Caps, hasCommand, hasSymbol, loadCapabilities, useCapabilities } from './capabilities'
import { FcxClient, type Status, wsUrlFor } from './fcx'
import { Icon, type IconName } from './Icon'
import { syncLayoutOnConnect } from './layout'
import { InfoPage } from './pages/Info'
import { KeyboardPage } from './pages/Keyboard'
import { ToolsPage, toolSymbols } from './pages/Tools'
import { TrackpadPage } from './pages/Trackpad'

// One connection for the whole app, opened at load.
const client = new FcxClient(wsUrlFor(location))
loadCapabilities(client)
syncLayoutOnConnect(client)

type Route = 'keyboard' | 'trackpad' | 'tools' | 'info'

interface Tab {
  route: Route
  title: string
  icon: IconName
  /** Whether the server can do what the page needs. */
  available: (caps: Caps) => boolean
}

const tabs: Tab[] = [
  { route: 'keyboard', title: 'Keyboard', icon: 'keyboard', available: (c) => hasCommand(c, 'keyboard_type_text') },
  { route: 'trackpad', title: 'Trackpad', icon: 'cursor', available: (c) => hasCommand(c, 'mouse_move') },
  { route: 'tools', title: 'Tools', icon: 'equalizer', available: (c) => toolSymbols.some((s) => hasSymbol(c, s)) },
  { route: 'info', title: 'Info', icon: 'info', available: () => true },
]

/** Hash routing (#/trackpad): the server only serves /<password>/. A route
 *  the server can't serve falls back to the first page it can. */
function currentRoute(visible: Tab[]): Route {
  const r = location.hash.replace(/^#\/?/, '')
  if (visible.some((t) => t.route === r)) return r as Route
  return visible.find((t) => t.route === 'trackpad')?.route ?? visible[0].route
}

function useRoute(visible: Tab[]): Route {
  const [hash, setHash] = useState(location.hash)
  useEffect(() => {
    const onHash = () => setHash(location.hash)
    addEventListener('hashchange', onHash)
    return () => removeEventListener('hashchange', onHash)
  }, [])
  void hash // re-render on change; the route is read from location
  return currentRoute(visible)
}

function useStatus(): Status {
  const [status, setStatus] = useState(client.status)
  useEffect(() => client.onStatus(setStatus), [])
  return status
}

const statusColor: Record<Status, string> = {
  open: 'bg-green-500',
  connecting: 'bg-yellow-500',
  closed: 'bg-red-500',
}

export function App() {
  const caps = useCapabilities()
  const visible = tabs.filter((t) => t.available(caps))
  const route = useRoute(visible)
  const status = useStatus()
  const title = tabs.find((t) => t.route === route)!.title

  return (
    <div class="h-full flex flex-col">
      <div class="relative flex justify-center py-2 px-4 border-b border-neutral-700">
        <h1 class="text-base font-semibold">{title}</h1>
        <span
          class={`absolute right-4 top-1/2 -translate-y-1/2 size-2 rounded-full ${statusColor[status]}`}
          title={`connection: ${status}`}
        />
      </div>
      <div class="relative grow overflow-scroll">
        {route === 'keyboard' && <KeyboardPage client={client} />}
        {route === 'trackpad' && <TrackpadPage client={client} />}
        {route === 'tools' && <ToolsPage client={client} />}
        {route === 'info' && <InfoPage caps={caps} />}
      </div>
      <nav class="w-full p-2 border-t border-neutral-700">
        <ul class="flex justify-center gap-4">
          {visible.map((t) => (
            <li key={t.route} class={t.route === route ? 'bg-base-300' : ''}>
              <a href={`#/${t.route}`} title={t.title} class="block px-4 py-2">
                <Icon name={t.icon} />
              </a>
            </li>
          ))}
        </ul>
      </nav>
    </div>
  )
}
