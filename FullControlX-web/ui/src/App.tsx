import { useEffect, useState } from 'preact/hooks'
import { FcxClient, type Status, wsUrlFor } from './fcx'
import { Icon, type IconName } from './Icon'
import { syncLayoutOnConnect } from './layout'
import { InfoPage } from './pages/Info'
import { KeyboardPage } from './pages/Keyboard'
import { ToolsPage } from './pages/Tools'
import { TrackpadPage } from './pages/Trackpad'

// One connection for the whole app, opened at load.
const client = new FcxClient(wsUrlFor(location))
syncLayoutOnConnect(client)

type Route = 'keyboard' | 'trackpad' | 'tools' | 'info'

const tabs: Array<{ route: Route; title: string; icon: IconName }> = [
  { route: 'keyboard', title: 'Keyboard', icon: 'keyboard' },
  { route: 'trackpad', title: 'Trackpad', icon: 'cursor' },
  { route: 'tools', title: 'Tools', icon: 'equalizer' },
  { route: 'info', title: 'Info', icon: 'info' },
]

/** Hash routing (#/trackpad): the server only serves /<password>/. */
function currentRoute(): Route {
  const r = location.hash.replace(/^#\/?/, '')
  return tabs.some((t) => t.route === r) ? (r as Route) : 'trackpad'
}

function useRoute(): Route {
  const [route, setRoute] = useState(currentRoute)
  useEffect(() => {
    const onHash = () => setRoute(currentRoute())
    addEventListener('hashchange', onHash)
    return () => removeEventListener('hashchange', onHash)
  }, [])
  return route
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
  const route = useRoute()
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
        {route === 'info' && <InfoPage />}
      </div>
      <nav class="w-full p-2 border-t border-neutral-700">
        <ul class="flex justify-center gap-4">
          {tabs.map((t) => (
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
