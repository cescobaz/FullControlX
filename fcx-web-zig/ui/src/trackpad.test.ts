import { describe, expect, it } from 'vitest'
import { type Action, type State, type Touch, type TouchEventName, handleTimer, handleTouch, initialState } from './trackpad'

const t = (id: number, ts: number, x = 0, y = 0): Touch => ({ id, ts, x, y })

/** Feeds events in order, collecting every action. */
function run(events: Array<[TouchEventName, Touch[]] | 'timer'>, from: State = initialState) {
  let state = from
  const actions: Action[] = []
  for (const e of events) {
    const step = e === 'timer' ? handleTimer(state) : handleTouch(state, e[0], e[1])
    state = step.state
    actions.push(...step.actions)
  }
  return { state, actions }
}

const types = (actions: Action[]) => actions.map((a) => a.type)

describe('trackpad', () => {
  it('one finger drag moves', () => {
    const { actions, state } = run([
      ['touchstart', [t(1, 0, 10, 10)]],
      ['touchmove', [t(1, 10, 15, 12)]],
      ['touchmove', [t(1, 20, 25, 7)]],
      ['touchend', [t(1, 30, 25, 7)]],
    ])
    expect(actions).toEqual([
      { type: 'move', dx: 5, dy: 2 },
      { type: 'move', dx: 10, dy: -5 },
    ])
    expect(state.name).toBe('init')
    expect(state.touches.size).toBe(0)
  })

  it('one tap left clicks after the timer', () => {
    const { actions, state } = run([['touchstart', [t(1, 0)]], ['touchend', [t(1, 100)]]])
    expect(actions).toEqual([{ type: 'set_timer', ms: 200 }])
    expect(state.name).toBe('will_left_click')
    const fired = handleTimer(state)
    expect(fired.actions).toEqual([{ type: 'left_click' }])
    expect(fired.state.name).toBe('init')
  })

  it('a slow tap does nothing and returns to init', () => {
    const { actions, state } = run([['touchstart', [t(1, 0)]], ['touchend', [t(1, 400)]]])
    expect(actions).toEqual([])
    expect(state.name).toBe('init')
  })

  it('tap tap double clicks', () => {
    const { actions, state } = run([
      ['touchstart', [t(1, 0)]],
      ['touchend', [t(1, 50)]],
      ['touchstart', [t(2, 120)]],
      ['touchend', [t(2, 180)]],
    ])
    expect(types(actions)).toEqual(['set_timer', 'cancel_timer', 'double_click'])
    expect(state.name).toBe('init')
    // the cancelled timer firing late changes nothing
    expect(handleTimer(state).actions).toEqual([])
  })

  it('tap then tap-and-drag drags', () => {
    const { actions, state } = run([
      ['touchstart', [t(1, 0)]],
      ['touchend', [t(1, 50)]],
      ['touchstart', [t(2, 120, 0, 0)]],
      ['touchmove', [t(2, 130, 4, 6)]],
      ['touchmove', [t(2, 140, 5, 6)]],
      ['touchend', [t(2, 500, 5, 6)]],
    ])
    expect(actions).toEqual([
      { type: 'set_timer', ms: 200 },
      { type: 'cancel_timer' },
      { type: 'start_dragging' },
      { type: 'drag', dx: 4, dy: 6 },
      { type: 'drag', dx: 1, dy: 0 },
      { type: 'stop_dragging' },
    ])
    expect(state.name).toBe('init')
  })

  it('two finger tap right clicks', () => {
    const { actions } = run([
      ['touchstart', [t(1, 0), t(2, 0)]],
      ['touchend', [t(1, 80), t(2, 80)]],
    ])
    expect(actions).toEqual([{ type: 'right_click' }])
  })

  it('two finger tap lifted one at a time right clicks', () => {
    const { actions } = run([
      ['touchstart', [t(1, 0)]],
      ['touchstart', [t(2, 10)]],
      ['touchend', [t(1, 80)]],
      ['touchend', [t(2, 90)]],
    ])
    expect(actions).toEqual([{ type: 'right_click' }])
  })

  it('two finger drag scrolls with the average delta', () => {
    const { actions } = run([
      ['touchstart', [t(1, 0, 0, 0), t(2, 0, 100, 0)]],
      ['touchmove', [t(1, 10, 0, 10), t(2, 10, 100, 21)]],
      ['touchend', [t(1, 20), t(2, 20)]],
    ])
    expect(actions).toEqual([{ type: 'scroll', dx: 0, dy: 15 }])
  })

  it('three finger drag drags', () => {
    const start = [t(1, 0, 0, 0), t(2, 0, 10, 0), t(3, 0, 20, 0)]
    const { actions, state } = run([
      ['touchstart', start],
      ['touchmove', [t(1, 10, 3, 3), t(2, 10, 13, 3), t(3, 10, 23, 3)]],
      ['touchmove', [t(1, 20, 4, 3), t(2, 20, 14, 3), t(3, 20, 24, 3)]],
      ['touchend', [t(1, 30), t(2, 30), t(3, 30)]],
    ])
    expect(actions).toEqual([
      { type: 'start_dragging' },
      { type: 'drag', dx: 3, dy: 3 },
      { type: 'drag', dx: 1, dy: 0 },
      { type: 'stop_dragging' },
    ])
    expect(state.name).toBe('init')
  })

  it('three finger tap does nothing', () => {
    const { actions, state } = run([
      ['touchstart', [t(1, 0), t(2, 0), t(3, 0)]],
      ['touchend', [t(1, 80), t(2, 80), t(3, 80)]],
    ])
    expect(actions).toEqual([])
    expect(state.name).toBe('init')
    expect(state.touches.size).toBe(0)
  })

  it('two fingers landing and lifting during the click wait drop the click', () => {
    const { actions, state } = run([
      ['touchstart', [t(1, 0)]],
      ['touchend', [t(1, 50)]],
      ['touchstart', [t(2, 100), t(3, 100)]],
      ['touchend', [t(2, 150), t(3, 150)]],
    ])
    expect(actions).toEqual([{ type: 'set_timer', ms: 200 }])
    expect(state.name).toBe('init')
    // the timer still fires (no cancel_timer was sent) but clicks nothing
    expect(handleTimer(state).actions).toEqual([])
  })

  it('a slow two finger hold does nothing and returns to init', () => {
    const { actions, state } = run([
      ['touchstart', [t(1, 0), t(2, 0)]],
      ['touchend', [t(1, 400), t(2, 400)]],
    ])
    expect(actions).toEqual([])
    expect(state.name).toBe('init')
    expect(state.touches.size).toBe(0)
  })

  it('after one finger lifts slowly, the other one moves the pointer', () => {
    const { actions, state } = run([
      ['touchstart', [t(1, 0, 0, 0), t(2, 0, 50, 50)]],
      ['touchend', [t(1, 400)]], // too slow for a right click
      ['touchmove', [t(2, 410, 53, 54)]],
      ['touchend', [t(2, 420, 53, 54)]],
    ])
    expect(actions).toEqual([{ type: 'move', dx: 3, dy: 4 }])
    expect(state.name).toBe('init')
    expect(state.touches.size).toBe(0)
  })

  it('a second finger added mid-move switches from move to scroll', () => {
    const { actions } = run([
      ['touchstart', [t(1, 0, 0, 0)]],
      ['touchmove', [t(1, 10, 5, 0)]],
      ['touchstart', [t(2, 20, 100, 0)]],
      ['touchmove', [t(1, 30, 5, 10), t(2, 30, 100, 10)]],
      ['touchend', [t(1, 40), t(2, 40)]],
    ])
    expect(actions).toEqual([
      { type: 'move', dx: 5, dy: 0 },
      { type: 'scroll', dx: 0, dy: 10 },
    ])
  })

  it('a move from an unknown touch is a zero move and starts tracking it', () => {
    const { actions, state } = run([['touchmove', [t(7, 0, 30, 30)]]])
    expect(actions).toEqual([{ type: 'move', dx: 0, dy: 0 }])
    expect(state.touches.get(7)).toEqual(t(7, 0, 30, 30))
    // the next move is measured from there
    const next = handleTouch(state, 'touchmove', [t(7, 10, 32, 29)])
    expect(next.actions).toEqual([{ type: 'move', dx: 2, dy: -1 }])
  })

  it('touchcancel while dragging stops dragging', () => {
    const { actions } = run([
      ['touchstart', [t(1, 0), t(2, 0), t(3, 0)]],
      ['touchmove', [t(1, 10, 1, 1), t(2, 10, 1, 1), t(3, 10, 1, 1)]],
      ['touchcancel', [t(1, 20), t(2, 20), t(3, 20)]],
    ])
    expect(types(actions)).toEqual(['start_dragging', 'drag', 'stop_dragging'])
  })
})
