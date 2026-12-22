// What the server can do, from system_info's `capabilities`, so pages can
// hide what would fail (e.g. no brightness keys on Windows). Fetched once at
// load and shared. While it is loading, or when the server is too old to send
// it, everything counts as available.

import { useEffect, useState } from 'preact/hooks'
import { type Capabilities, type FcxClient, type SystemInfo, fetchInfo } from './fcx'

/** null: unknown, assume everything works. */
export type Caps = Capabilities | null

let info: Promise<SystemInfo> | null = null

/** system_info, fetched once and shared by every page. On failure the next
 *  call fetches again. */
export function sharedInfo(): Promise<SystemInfo> {
  if (!info) {
    info = fetchInfo(location)
    info.catch(() => {
      info = null
    })
  }
  return info
}

let known: Caps = null
let loaded = false
const listeners = new Set<(c: Caps) => void>()

function load(): void {
  sharedInfo().then(
    (i) => {
      loaded = true
      known = i.capabilities ?? null // older server: unknown
      for (const fn of listeners) fn(known)
    },
    () => {}, // unknown for now: keep everything, try again on reconnect
  )
}

/** Loads the capabilities now, and again each time the connection opens
 *  until it works (the server may be down when the page loads). */
export function loadCapabilities(client: FcxClient): void {
  load()
  client.onStatus((s) => s === 'open' && !loaded && load())
}

/** The server's capabilities; re-renders when they arrive. */
export function useCapabilities(): Caps {
  const [caps, setCaps] = useState<Caps>(known)
  useEffect(() => {
    listeners.add(setCaps)
    setCaps(known) // may have arrived before this effect ran
    return () => {
      listeners.delete(setCaps)
    }
  }, [])
  return caps
}

/** The current capabilities, without React (null until they arrive). */
export function currentCapabilities(): Caps {
  return known
}

export function hasCommand(caps: Caps, cmd: string): boolean {
  return !caps || caps.commands.includes(cmd)
}

/** Whether keyboard_type_symbol takes `symbol`. */
export function hasSymbol(caps: Caps, symbol: string): boolean {
  if (!caps) return true
  if (!caps.commands.includes('keyboard_type_symbol')) return false
  return caps.keyboard?.symbols.includes(symbol) ?? false
}
