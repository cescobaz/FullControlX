import { hasSymbol, useCapabilities } from '../capabilities'
import type { FcxClient } from '../fcx'
import { Icon, type IconName } from '../Icon'

interface Button {
  title: string
  /** keyboard_type_symbol name */
  value: string
  icon: IconName
}

const rows: Button[][] = [
  [
    { title: 'Brightness Down', value: 'brightnessdown', icon: 'sun-line' },
    { title: 'Brightness Up', value: 'brightnessup', icon: 'sun-fill' },
  ],
  [
    { title: 'Left', value: 'left', icon: 'arrow-left' },
    { title: 'Down', value: 'down', icon: 'arrow-down' },
    { title: 'Up', value: 'up', icon: 'arrow-up' },
    { title: 'Right', value: 'right', icon: 'arrow-right' },
  ],
  [
    { title: 'Back', value: 'back', icon: 'skip-back' },
    { title: 'Play/Pause', value: 'playpause', icon: 'play' },
    { title: 'Forward', value: 'forward', icon: 'skip-forward' },
  ],
  [
    { title: 'Volume Down', value: 'volumedown', icon: 'volume-down' },
    { title: 'Mute', value: 'mute', icon: 'volume-mute' },
    { title: 'Volume Up', value: 'volumeup', icon: 'volume-up' },
  ],
]

/** Every symbol the page uses: the tab shows when the server takes any. */
export const toolSymbols = rows.flat().map((b) => b.value)

export function ToolsPage({ client }: { client: FcxClient }) {
  const caps = useCapabilities()
  // Drop buttons the server can't type, then rows left empty.
  const shown = rows.map((row) => row.filter((b) => hasSymbol(caps, b.value))).filter((row) => row.length > 0)
  return (
    <div class="h-full flex flex-col justify-end">
      <div class="overflow-scroll flex flex-col justify-start gap-6 p-4">
        {shown.map((row, i) => (
          <div key={i} class="flex justify-center gap-4">
            {row.map((b) => (
              <button key={b.value} type="button" title={b.title} onClick={() => client.send('keyboard_type_symbol', b.value)}>
                <Icon name={b.icon} class="size-12" />
              </button>
            ))}
          </div>
        ))}
      </div>
    </div>
  )
}
