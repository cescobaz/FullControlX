// WebSocket client for FullControlX-web's /<password>/ws: sends requests
// `[id, cmd, ...params]` and matches each response `{id, error, payload}`
// to its request. Reconnects on its own when the connection drops.

export interface Response<P = unknown> {
  /** null when the server could not read the request's id (bad JSON). */
  id: number | null
  error: string | null
  payload: P | null
}

export interface SystemInfo {
  os_version: string
  username: string
  full_user_name: string
  home_directory: string
  hostname: string
  /** Missing from older servers: then assume everything works. */
  capabilities?: Capabilities
}

/** What the server can do (system_info's `capabilities`). */
export interface Capabilities {
  version: number
  /** Request names the server answers for real. */
  commands: string[]
  /** null when the server has no keyboard. */
  keyboard: {
    /** Names keyboard_type_symbol accepts. */
    symbols: string[]
    /** null when layouts can't be set (macOS, Windows). */
    layout: string | null
  } | null
}

export type Status = 'connecting' | 'open' | 'closed'

type Param = string | number

interface Pending {
  resolve: (r: Response) => void
  reject: (e: Error) => void
}

const maxId = 0xffff_ffff // request ids are u32

export class FcxClient {
  status: Status = 'connecting'
  private ws: WebSocket | null = null
  private nextId = 1
  private pending = new Map<number, Pending>()
  private listeners = new Set<(s: Status) => void>()
  private retryMs = 250
  private stopped = false

  /** `url` is the WebSocket URL, e.g. ws://host:4043/<password>/ws */
  constructor(private url: string) {
    this.open()
  }

  onStatus(fn: (s: Status) => void): () => void {
    this.listeners.add(fn)
    return () => this.listeners.delete(fn)
  }

  /** Sends a command and resolves with its response. Rejects when not
   *  connected (commands are not queued: a stale mouse move is useless). */
  call<P = unknown>(cmd: string, ...params: Param[]): Promise<Response<P>> {
    const ws = this.ws
    if (!ws || ws.readyState !== WebSocket.OPEN) return Promise.reject(new Error('not connected'))
    const id = this.nextId
    this.nextId = id >= maxId ? 1 : id + 1
    return new Promise<Response<P>>((resolve, reject) => {
      this.pending.set(id, { resolve: resolve as (r: Response) => void, reject })
      ws.send(JSON.stringify([id, cmd, ...params]))
    })
  }

  /** Fire and forget: errors are logged, not thrown. */
  send(cmd: string, ...params: Param[]): void {
    this.call(cmd, ...params).then(
      (r) => r.error && console.warn(`fcx ${cmd}: ${r.error}`),
      () => {}, // not connected: drop it
    )
  }

  close(): void {
    this.stopped = true
    this.ws?.close()
  }

  private setStatus(s: Status) {
    this.status = s
    for (const fn of this.listeners) fn(s)
  }

  private open() {
    this.setStatus('connecting')
    const ws = new WebSocket(this.url)
    this.ws = ws
    ws.onopen = () => {
      this.retryMs = 250
      this.setStatus('open')
    }
    ws.onmessage = (ev) => {
      if (typeof ev.data !== 'string') return
      let r: Response
      try {
        r = JSON.parse(ev.data)
      } catch {
        console.warn('fcx: bad response', ev.data)
        return
      }
      if (r.id === null) {
        // The server could not read a request's id, so it cannot say which
        // call failed. The client only sends valid requests: a bug.
        console.warn(`fcx: request rejected: ${r.error}`)
        return
      }
      const p = this.pending.get(r.id)
      if (!p) return
      this.pending.delete(r.id)
      p.resolve(r)
    }
    ws.onclose = () => {
      this.ws = null
      for (const p of this.pending.values()) p.reject(new Error('connection closed'))
      this.pending.clear()
      this.setStatus('closed')
      if (this.stopped) return
      setTimeout(() => this.open(), this.retryMs)
      this.retryMs = Math.min(this.retryMs * 2, 5000)
    }
  }
}

/** ws://…/<password>/ws for a page served at …/<password>/ */
export function wsUrlFor(page: Location): string {
  const url = new URL('ws', page.href)
  url.protocol = page.protocol === 'https:' ? 'wss:' : 'ws:'
  url.hash = ''
  url.search = ''
  return url.href
}

/** GET …/<password>/info */
export async function fetchInfo(page: Location): Promise<SystemInfo> {
  const url = new URL('info', page.href)
  url.hash = ''
  url.search = ''
  const res = await fetch(url, { cache: 'no-store' })
  if (!res.ok) throw new Error(`HTTP ${res.status}`)
  const body = (await res.json()) as Response<SystemInfo>
  if (body.error || !body.payload) throw new Error(body.error ?? 'no payload')
  return body.payload
}
