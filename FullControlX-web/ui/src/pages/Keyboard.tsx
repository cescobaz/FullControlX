import { useRef, useState } from 'preact/hooks'
import { type Caps, hasCommand, useCapabilities } from '../capabilities'
import type { FcxClient } from '../fcx'
import { commonLayouts, savedLayout, setLayout } from '../layout'
import { type LiveKey, liveDiff } from '../live'

const liveStorageKey = 'fcx.keyboardLive'

function savedLive(): boolean {
  try {
    return localStorage.getItem(liveStorageKey) !== '0'
  } catch {
    return true
  }
}

function saveLive(on: boolean): void {
  try {
    localStorage.setItem(liveStorageKey, on ? '1' : '0')
  } catch {
    // private mode: not remembered
  }
}

/** The key that deletes left of the cursor: "backspace" on Linux, "delete"
 *  on macOS (its Backspace key is named Delete). */
function backspaceSymbol(caps: Caps): string {
  const symbols = caps?.keyboard?.symbols
  if (!symbols || symbols.includes('backspace')) return 'backspace'
  return symbols.includes('delete') ? 'delete' : 'backspace'
}

/** One key in the feedback box. */
interface Sent {
  id: number
  label: string
  /** Not a character: drawn dimmed. */
  special: boolean
  failed: boolean
}

/** The feedback box shows the last keys only, without scrolling. */
const maxSent = 200

const symbolLabels: Record<string, string> = { backspace: '⌫', left: '←', right: '→' }

function charLabel(c: string): Pick<Sent, 'label' | 'special'> {
  if (c === '\n') return { label: '⏎', special: true }
  if (c === '\t') return { label: '⇥', special: true }
  if (c === ' ') return { label: '␣', special: true }
  return { label: c, special: false }
}

export function KeyboardPage({ client }: { client: FcxClient }) {
  const [layout, setLayoutText] = useState(savedLayout)
  const [message, setMessage] = useState<string | null>(null)
  const caps = useCapabilities()
  const canSetLayout = hasCommand(caps, 'keyboard_set_layout')
  const [live, setLiveState] = useState(savedLive)
  const [sent, setSent] = useState<Sent[]>([])
  const textarea = useRef<HTMLTextAreaElement>(null)
  // The text the computer has, as far as live mode knows.
  const typed = useRef('')
  const nextSentId = useRef(1)

  const setLive = (on: boolean) => {
    saveLive(on)
    setLiveState(on)
    setMessage(null)
    // What is already in the textarea was not typed live: start from it.
    typed.current = textarea.current?.value ?? ''
  }

  const markFailed = (ids: number[]) =>
    setSent((all) => all.map((s) => (ids.includes(s.id) ? { ...s, failed: true } : s)))

  // Sends the keys in order (one WebSocket, answered in order) and adds them
  // to the feedback box; a key the server could not type turns red.
  const sendLive = (keys: LiveKey[]) => {
    const added: Sent[] = []
    for (const key of keys) {
      const labels =
        key.kind === 'text'
          ? Array.from(key.text).map(charLabel)
          : [{ label: symbolLabels[key.symbol], special: true }]
      const ids = labels.map((l) => {
        const id = nextSentId.current++
        added.push({ id, ...l, failed: false })
        return id
      })
      const call =
        key.kind === 'text'
          ? client.call('keyboard_type_text', key.text)
          : client.call(
              'keyboard_type_symbol',
              key.symbol === 'backspace' ? backspaceSymbol(caps) : key.symbol,
            )
      call.then(
        (r) => r.error && markFailed(ids),
        () => markFailed(ids),
      )
    }
    setSent((all) => [...all, ...added].slice(-maxSent))
  }

  const onLiveInput = (ev: Event) => {
    const value = (ev.currentTarget as HTMLTextAreaElement).value
    const keys = liveDiff(typed.current, value)
    typed.current = value
    if (keys.length) sendLive(keys)
  }

  // Backspace in an empty textarea changes nothing, so no input event: send
  // it from the key event (still deletes on the computer).
  const onLiveKeyDown = (ev: KeyboardEvent) => {
    const el = ev.currentTarget as HTMLTextAreaElement
    if (ev.key === 'Backspace' && el.selectionStart === 0 && el.selectionEnd === 0) {
      sendLive([{ kind: 'symbol', symbol: 'backspace' }])
    }
  }

  // Read the text from the form at submit time (no state copy to go stale).
  // The textarea keeps its text after Send.
  const onSubmit = async (ev: SubmitEvent) => {
    ev.preventDefault()
    const text = new FormData(ev.currentTarget as HTMLFormElement).get('text')
    if (typeof text !== 'string' || !text) return
    setMessage(null)
    try {
      const r = await client.call('keyboard_type_text', text)
      // The server types what it can and fails when some characters are not on
      // the layout (or need dead keys, which it does not use yet).
      if (r.error) setMessage(`Some characters could not be typed with layout "${savedLayout()}".`)
    } catch (e) {
      setMessage((e as Error).message)
    }
  }

  const onLayout = async (ev: SubmitEvent) => {
    ev.preventDefault()
    const value = layout.trim()
    if (!value) return
    try {
      const error = await setLayout(client, value)
      setMessage(error ? `Layout "${value}" not available: ${error}` : `Layout set to "${value}".`)
    } catch (e) {
      setMessage((e as Error).message)
    }
  }

  return (
    <div class="grow w-full max-w-xl mx-auto">
      <form onSubmit={onSubmit}>
        <div class="flex flex-col items-stretch gap-4 p-4">
          <label class="flex items-center gap-2 text-sm">
            <input
              type="checkbox"
              checked={live}
              onChange={(ev) => setLive((ev.currentTarget as HTMLInputElement).checked)}
              class="accent-yellow-500"
            />
            Live: send each key while typing
          </label>
          <textarea
            ref={textarea}
            name="text"
            placeholder={live ? 'Type here, keys go out as you type' : 'Type something to send'}
            onInput={live ? onLiveInput : undefined}
            onKeyDown={live ? onLiveKeyDown : undefined}
            // The computer gets the text as typed. Keep autoCorrect camelCase:
            // Preact sets the lowercase one as a boolean property, and "off" is
            // truthy.
            autoCorrect="off"
            autocapitalize="off"
            autocomplete="off"
            spellcheck={false}
          />
          {live ? (
            <div class="flex flex-col gap-2">
              <div
                aria-label="Keys sent"
                class="h-24 px-3 py-2 overflow-hidden flex flex-wrap content-end font-mono text-lg leading-6 border border-divider break-all"
              >
                {sent.length === 0 && <span class="text-sm text-neutral-500">Keys sent show here.</span>}
                {sent.map((s) => (
                  <span
                    key={s.id}
                    class={`whitespace-pre ${s.failed ? 'text-red-500 line-through' : s.special ? 'text-neutral-500' : ''}`}
                  >
                    {s.label}
                  </span>
                ))}
              </div>
              <input type="button" value="Clear" onClick={() => setSent([])} />
            </div>
          ) : (
            <input type="submit" value="Send" />
          )}
        </div>
      </form>
      {canSetLayout && (
        <form onSubmit={onLayout}>
          <div class="flex items-stretch gap-2 px-4">
            <label class="flex grow items-center gap-2">
              <span class="text-sm">Layout</span>
              <input
                name="layout"
                list="fcx-layouts"
                value={layout}
                onInput={(ev) => setLayoutText((ev.currentTarget as HTMLInputElement).value)}
                autoCorrect="off"
                autocapitalize="off"
                autocomplete="off"
                spellcheck={false}
                class="grow min-w-0"
              />
            </label>
            <datalist id="fcx-layouts">
              {commonLayouts.map((l) => (
                <option key={l} value={l} />
              ))}
            </datalist>
            <input type="submit" value="Set" />
          </div>
          <p class="px-4 pt-1 text-xs text-neutral-400">
            Must match the computer's keyboard layout, e.g. it, de(nodeadkeys).
          </p>
        </form>
      )}
      {message && <p class="p-4 text-sm text-yellow-500">{message}</p>}
    </div>
  )
}
