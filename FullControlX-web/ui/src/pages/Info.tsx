import { useEffect, useMemo, useState } from 'preact/hooks'
import { renderSVG } from 'uqr'
import { type Caps, sharedInfo } from '../capabilities'
import type { SystemInfo } from '../fcx'
import hand from '../../../../assets/FullControlX-icon-hand-only.svg'

/** This page's URL without the hash: …/<password>/ */
function pageUrl(): string {
  return location.origin + location.pathname
}

/** Same page, reached by host name: what a phone on the LAN should open. */
function hostnameUrl(hostname: string): string {
  const port = location.port ? `:${location.port}` : ''
  return `${location.protocol}//${hostname}${port}${location.pathname}`
}

/** Small boxed names, wrapped: readable where a comma list is not. */
function Chips({ names }: { names: string[] }) {
  return (
    <div class="flex flex-wrap gap-1 max-h-48 overflow-y-auto py-1">
      {names.map((n) => (
        <span key={n} class="px-1.5 py-0.5 text-xs font-mono bg-neutral-800">
          {n}
        </span>
      ))}
    </div>
  )
}

/** A folded list with its count in the title. */
function Fold({ title, names }: { title: string; names: string[] }) {
  return (
    <details>
      <summary class="cursor-pointer text-sm">{`${title} (${names.length})`}</summary>
      <Chips names={names} />
    </details>
  )
}

function Yes({ ok, text }: { ok: boolean; text?: string }) {
  return <span class={ok ? 'text-green-500' : 'text-neutral-500'}>{text ?? (ok ? 'yes' : 'no')}</span>
}

/** Folded by default: it matters when a page or button is missing. */
function CapabilitiesSection({ caps }: { caps: Caps }) {
  const has = (cmd: string) => caps?.commands.includes(cmd) ?? false
  const symbols = caps?.keyboard?.symbols ?? []
  const layout = caps?.keyboard?.layout
  return (
    <details class="w-full">
      <summary class="cursor-pointer">
        <h2 class="inline">Capabilities</h2>
        <p class="text-sm text-neutral-400">What this computer lets you control. Pages and buttons it can't serve are hidden.</p>
      </summary>
      {caps ? (
        <div class="flex flex-col gap-2 pt-2">
          <table class="text-sm self-start">
            <tbody>
              <tr>
                <td class="pr-4">Mouse</td>
                <td><Yes ok={has('mouse_move')} /></td>
              </tr>
              <tr>
                <td class="pr-4">Typing text</td>
                <td><Yes ok={has('keyboard_type_text')} /></td>
              </tr>
              <tr>
                <td class="pr-4">Keys and media</td>
                <td><Yes ok={symbols.length > 0} text={symbols.length > 0 ? `${symbols.length} keys` : 'no'} /></td>
              </tr>
              <tr>
                <td class="pr-4">Keyboard layout</td>
                <td>
                  <Yes ok={has('keyboard_set_layout')} text={has('keyboard_set_layout') ? (layout ?? 'none loaded') : 'set by the computer'} />
                </td>
              </tr>
            </tbody>
          </table>
          <Fold title="Commands" names={caps.commands} />
          {symbols.length > 0 && <Fold title="Keys" names={symbols} />}
        </div>
      ) : (
        <p class="pt-2 text-sm text-neutral-400">Unknown (loading, or an older server): everything is shown.</p>
      )}
    </details>
  )
}

export function InfoPage({ caps }: { caps: Caps }) {
  const [info, setInfo] = useState<SystemInfo | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    sharedInfo().then(setInfo, (e: Error) => setError(e.message))
  }, [])

  const urls = useMemo(() => {
    const list = [pageUrl()]
    if (info) {
      const byName = hostnameUrl(info.hostname)
      if (!list.includes(byName)) list.push(byName)
    }
    return list
  }, [info])
  const qrUrl = urls[urls.length - 1]
  const qrSvg = useMemo(() => renderSVG(qrUrl, { border: 2 }), [qrUrl])

  return (
    <div class="m-auto flex flex-col gap-4 justify-start items-start p-4 max-w-xl select-text">
      <div>
        <h2>Host</h2>
        {error && <p class="text-red-400">{error}</p>}
        {info && (
          <div>
            {Object.entries(info)
              .filter(([key]) => key !== 'capabilities')
              .map(([key, value]) => (
                <div key={key}>{`${key}: ${value}`}</div>
              ))}
          </div>
        )}
      </div>
      <CapabilitiesSection caps={caps} />
      <div>
        <h2>URLs</h2>
        <ul>
          {urls.map((u) => (
            <li key={u} class="break-all">
              <a href={u} target="_blank">{u}</a>
            </li>
          ))}
        </ul>
      </div>
      <div>
        <h2>QR code</h2>
        <p class="break-all">{qrUrl}</p>
        <div class="w-64 bg-white" dangerouslySetInnerHTML={{ __html: qrSvg }} />
      </div>
      <div>
        <div class="flex items-center gap-3 pb-1">
          <img src={hand} alt="" class="h-10" />
          <h2>FullControlX</h2>
        </div>
        <p>
          FullControlX is the official Open Source "spinoff" of the commercial app{' '}
          <a href="https://fullcontrol.cescobaz.com" target="_blank">FullControl</a>.
        </p>
        <p>
          Developed and maintained by Francesco Burelli. More info at{' '}
          <a href="https://github.com/cescobaz/FullControlX" target="_blank">Github Project Homepage</a>.
        </p>
      </div>
    </div>
  )
}
