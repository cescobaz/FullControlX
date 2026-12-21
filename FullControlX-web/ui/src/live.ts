// Live typing: each change to the textarea becomes the keys that make the same
// change on the computer. Phone keyboards rarely send usable key events
// (autocorrect, word completion, IME composition), so the page compares the
// text before and after each input instead.
//
// The computer's cursor is assumed to sit where the text ends, as it does
// after typing. An edit inside the text moves it left to the edit, deletes,
// types, and moves it back right.

export type LiveKey =
  | { kind: 'text'; text: string }
  | { kind: 'symbol'; symbol: 'backspace' | 'left' | 'right' }

/** The keys that turn `before` into `after`. Counts code points, so an emoji
 *  is one key. */
export function liveDiff(before: string, after: string): LiveKey[] {
  const a = Array.from(before)
  const b = Array.from(after)
  let prefix = 0
  while (prefix < a.length && prefix < b.length && a[prefix] === b[prefix]) prefix++
  let suffix = 0
  while (
    suffix < a.length - prefix &&
    suffix < b.length - prefix &&
    a[a.length - 1 - suffix] === b[b.length - 1 - suffix]
  )
    suffix++
  const deleted = a.length - prefix - suffix
  const inserted = b.slice(prefix, b.length - suffix).join('')
  if (deleted === 0 && !inserted) return []

  const keys: LiveKey[] = []
  const repeat = (symbol: 'backspace' | 'left' | 'right', n: number) => {
    for (let i = 0; i < n; i++) keys.push({ kind: 'symbol', symbol })
  }
  repeat('left', suffix)
  repeat('backspace', deleted)
  if (inserted) keys.push({ kind: 'text', text: inserted })
  repeat('right', suffix)
  return keys
}
