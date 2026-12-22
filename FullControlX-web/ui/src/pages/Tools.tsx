import { type Caps, hasSymbol, useCapabilities } from '../capabilities'
import type { FcxClient } from '../fcx'
import { Icon, type IconName } from '../Icon'

interface Button {
  title: string
  /** keyboard_type_symbol names for the key, best first: platforms name some
   *  keys differently. */
  values: string[]
  /** Drawn when set, otherwise `label`. */
  icon?: IconName
  label?: string
  /** A wider button, for the key used most. */
  wide?: boolean
}

const rows: Button[][] = [
  [
    { title: 'Brightness Down', values: ['brightnessdown'], icon: 'sun-line' },
    { title: 'Brightness Up', values: ['brightnessup'], icon: 'sun-fill' },
  ],
  [
    { title: 'Left', values: ['left'], icon: 'arrow-left' },
    { title: 'Down', values: ['down'], icon: 'arrow-down' },
    { title: 'Up', values: ['up'], icon: 'arrow-up' },
    { title: 'Right', values: ['right'], icon: 'arrow-right' },
  ],
  [
    { title: 'Back', values: ['back'], icon: 'skip-back' },
    { title: 'Play/Pause', values: ['playpause'], icon: 'play' },
    { title: 'Forward', values: ['forward'], icon: 'skip-forward' },
  ],
  [
    { title: 'Volume Down', values: ['volumedown'], icon: 'volume-down' },
    { title: 'Mute', values: ['mute'], icon: 'volume-mute' },
    { title: 'Volume Up', values: ['volumeup'], icon: 'volume-up' },
  ],
  [
    // "escape" on macOS and Windows, "esc" on Linux.
    { title: 'Esc', values: ['escape', 'esc'], label: 'Esc' },
    { title: 'Space', values: ['space'], icon: 'space', wide: true },
    // Forward delete. "forwarddelete" first: on macOS and Windows "delete"
    // is Backspace; only Linux, which has no "forwarddelete", names it "delete".
    { title: 'Delete', values: ['forwarddelete', 'delete'], label: 'Del' },
  ],
]

/** Every symbol the page uses: the tab shows when the server takes any. */
export const toolSymbols = rows.flat().flatMap((b) => b.values)

/** The first of the button's names the server takes, or none. */
function symbolFor(caps: Caps, b: Button): string | undefined {
  return b.values.find((v) => hasSymbol(caps, v))
}

export function ToolsPage({ client }: { client: FcxClient }) {
  const caps = useCapabilities()
  // Drop buttons the server can't type, then rows left empty.
  const shown = rows
    .map((row) => row.flatMap((b) => {
      const symbol = symbolFor(caps, b)
      return symbol ? [{ ...b, symbol }] : []
    }))
    .filter((row) => row.length > 0)
  return (
    <div class="h-full flex flex-col justify-end">
      <div class="overflow-scroll flex flex-col justify-start gap-6 p-4">
        {shown.map((row, i) => (
          <div key={i} class="flex justify-center gap-4">
            {row.map((b) => (
              <button
                key={b.title}
                type="button"
                title={b.title}
                class={b.wide ? 'w-40 flex justify-center' : undefined}
                onClick={() => client.send('keyboard_type_symbol', b.symbol)}
              >
                {b.icon ? (
                  <Icon name={b.icon} class="size-12" />
                ) : (
                  <span class="size-12 flex items-center justify-center text-xl font-semibold">{b.label}</span>
                )}
              </button>
            ))}
          </div>
        ))}
      </div>
    </div>
  )
}
