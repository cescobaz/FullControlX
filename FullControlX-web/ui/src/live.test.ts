import { describe, expect, it } from 'vitest'
import { liveDiff } from './live'

const text = (t: string) => ({ kind: 'text', text: t })
const sym = (s: string) => ({ kind: 'symbol', symbol: s })

describe('liveDiff', () => {
  it('sends nothing when nothing changed', () => {
    expect(liveDiff('abc', 'abc')).toEqual([])
  })

  it('types what is appended', () => {
    expect(liveDiff('ab', 'abc')).toEqual([text('c')])
    expect(liveDiff('', 'hello\n')).toEqual([text('hello\n')])
  })

  it('deletes from the end', () => {
    expect(liveDiff('abc', 'ab')).toEqual([sym('backspace')])
    expect(liveDiff('abc', '')).toEqual([sym('backspace'), sym('backspace'), sym('backspace')])
  })

  it('replaces the end (autocorrect)', () => {
    expect(liveDiff('the teh', 'the the ')).toEqual([sym('backspace'), sym('backspace'), text('he ')])
  })

  it('edits inside the text with arrows', () => {
    expect(liveDiff('ac', 'abc')).toEqual([sym('left'), text('b'), sym('right')])
    expect(liveDiff('abxc', 'abc')).toEqual([sym('left'), sym('backspace'), sym('right')])
  })

  it('counts an emoji as one key', () => {
    expect(liveDiff('a😀', 'a')).toEqual([sym('backspace')])
    expect(liveDiff('😀b', '😀😁b')).toEqual([sym('left'), text('😁'), sym('right')])
  })
})
