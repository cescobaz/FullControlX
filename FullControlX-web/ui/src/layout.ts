// The keyboard layout the server types text with (Linux: an xkb layout such as
// "it" or "de(nodeadkeys)"). It must match the computer's layout. The server
// starts with "us" and forgets the choice on restart, so the phone keeps it
// and sends it again every time the connection opens.

import { currentCapabilities, hasCommand } from './capabilities'
import type { FcxClient } from './fcx'

export const defaultLayout = 'us'

/** Shown as suggestions; any xkb layout(variant) works. */
export const commonLayouts = [
  'us',
  'us(intl)',
  'gb',
  'it',
  'de',
  'de(nodeadkeys)',
  'fr',
  'es',
  'pt',
  'ch',
  'ch(fr)',
  'be',
  'nl',
  'se',
  'no',
  'dk',
  'fi',
  'pl',
  'cz',
  'hu',
  'ru',
  'jp',
]

const storageKey = 'fcx.keyboardLayout'

export function savedLayout(): string {
  try {
    return localStorage.getItem(storageKey) || defaultLayout
  } catch {
    return defaultLayout
  }
}

function saveLayout(layout: string): void {
  try {
    localStorage.setItem(storageKey, layout)
  } catch {
    // private mode: works until the page reloads
  }
}

/** Asks the server to use `layout`; saves it only when the server accepts it. */
export async function setLayout(client: FcxClient, layout: string): Promise<string | null> {
  const r = await client.call('keyboard_set_layout', layout)
  if (r.error) return r.error
  saveLayout(layout)
  return null
}

/** Sends the saved layout whenever the connection (re)opens. */
export function syncLayoutOnConnect(client: FcxClient): void {
  const sync = () => {
    // Servers that can't set layouts (macOS, Windows) don't get asked.
    if (!hasCommand(currentCapabilities(), 'keyboard_set_layout')) return
    const layout = savedLayout()
    // "us" is the server's default; skip it so macOS and Windows (no layouts)
    // log nothing.
    if (layout !== defaultLayout) client.send('keyboard_set_layout', layout)
  }
  client.onStatus((s) => s === 'open' && sync())
  if (client.status === 'open') sync()
}
