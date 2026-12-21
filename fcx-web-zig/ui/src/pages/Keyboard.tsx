import type { FcxClient } from '../fcx'

export function KeyboardPage({ client }: { client: FcxClient }) {
  // Read the text from the form at submit time (no state copy to go stale).
  // The textarea keeps its text after Send, as in fcx-web.
  const onSubmit = (ev: SubmitEvent) => {
    ev.preventDefault()
    const text = new FormData(ev.currentTarget as HTMLFormElement).get('text')
    if (typeof text === 'string' && text) client.send('keyboard_type_text', text)
  }

  return (
    <div class="grow">
      <form onSubmit={onSubmit}>
        <div class="flex flex-col items-stretch gap-4 p-4">
          <textarea name="text" placeholder="Type something to send" />
          <input type="submit" value="Send" />
        </div>
      </form>
    </div>
  )
}
