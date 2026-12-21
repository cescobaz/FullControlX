import { useState } from 'preact/hooks'
import { hasCommand, useCapabilities } from '../capabilities'
import type { FcxClient } from '../fcx'
import { commonLayouts, savedLayout, setLayout } from '../layout'

export function KeyboardPage({ client }: { client: FcxClient }) {
  const [layout, setLayoutText] = useState(savedLayout)
  const [message, setMessage] = useState<string | null>(null)
  const canSetLayout = hasCommand(useCapabilities(), 'keyboard_set_layout')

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
          <textarea name="text" placeholder="Type something to send" />
          <input type="submit" value="Send" />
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
