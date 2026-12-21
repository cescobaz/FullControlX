import { useEffect, useMemo, useState } from 'preact/hooks'
import { renderSVG } from 'uqr'
import { type SystemInfo, fetchInfo } from '../fcx'

/** This page's URL without the hash: …/<password>/ */
function pageUrl(): string {
  return location.origin + location.pathname
}

/** Same page, reached by host name: what a phone on the LAN should open.
 *  The old Elixir web app put this one in its QR code too. */
function hostnameUrl(hostname: string): string {
  const port = location.port ? `:${location.port}` : ''
  return `${location.protocol}//${hostname}${port}${location.pathname}`
}

export function InfoPage() {
  const [info, setInfo] = useState<SystemInfo | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    fetchInfo(location).then(setInfo, (e: Error) => setError(e.message))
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
    <div class="m-auto flex flex-col gap-4 justify-start items-start p-4 max-w-xl">
      <div>
        <h2>Host</h2>
        {error && <p class="text-red-400">{error}</p>}
        {info && (
          <div>
            {Object.entries(info).map(([key, value]) => (
              <div key={key}>{`${key}: ${value}`}</div>
            ))}
          </div>
        )}
      </div>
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
        <h2>FullControlX</h2>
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
