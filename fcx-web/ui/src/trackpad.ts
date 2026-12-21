// Trackpad gesture state machine. A port of the old Elixir web app's
// TrackpadDriver (trackpad_driver.ex), moved from the server to the
// browser so gestures react without a network round trip.
//
//   one finger drag          -> move
//   one tap                  -> left click (after a 200 ms wait for a 2nd tap)
//   tap, then tap and drag   -> drag; tap, tap -> double click
//   two finger tap           -> right click
//   two finger drag          -> scroll
//   three finger drag        -> drag
//
// Pure: `handleTouch` / `handleTimer` take a state and return the next
// state plus the actions to run. The caller owns timers and the transport.

export interface Touch {
  id: number
  /** ms timestamp of the event that produced this touch */
  ts: number
  /** position relative to the trackpad element, CSS px */
  x: number
  y: number
}

export type TouchEventName = 'touchstart' | 'touchmove' | 'touchend' | 'touchcancel'

export type Action =
  | { type: 'move'; dx: number; dy: number }
  | { type: 'drag'; dx: number; dy: number }
  | { type: 'scroll'; dx: number; dy: number }
  | { type: 'left_click' }
  | { type: 'double_click' }
  | { type: 'right_click' }
  | { type: 'start_dragging' }
  | { type: 'stop_dragging' }
  | { type: 'set_timer'; ms: number }
  | { type: 'cancel_timer' }

type Name =
  | 'init'
  | 'one_touch_down'
  | 'two_touches_down'
  | 'three_touches_down'
  | 'many_touches_down'
  | 'will_left_click'
  | 'one_tap_dragging'
  | 'one_tap_dragged'
  | 'one_tap_and_one_touch_down'
  | 'dragged'
  | 'moved'

export interface State {
  name: Name
  /** fingers down, by id, as last seen */
  touches: ReadonlyMap<number, Touch>
  /** a left click is pending on the timer */
  waitingForTimer: boolean
}

export interface Step {
  state: State
  actions: Action[]
}

/** A tap must lift within this many ms of its last touch update. */
export const clickMaxTime = 250
/** How long a tap waits for a second tap before it becomes a left click. */
export const leftClickDelay = 200

export const initialState: State = { name: 'init', touches: new Map(), waitingForTimer: false }

export function handleTouch(state: State, event: TouchEventName, touches: Touch[]): Step {
  switch (event) {
    case 'touchstart':
      return touchStart(state, touches)
    case 'touchend':
      return touchEnd(state, touches)
    case 'touchcancel':
      return touchCancel(state, touches)
    case 'touchmove':
      return touchMove(state, touches)
  }
}

/** The pending left-click timer fired. */
export function handleTimer(state: State): Step {
  if (!state.waitingForTimer) return { state, actions: [] }
  return {
    state: { ...state, name: 'init', waitingForTimer: false },
    actions: [{ type: 'left_click' }],
  }
}

function touchStart(state: State, touches: Touch[]): Step {
  const stored = putTouches(state.touches, touches)
  switch (state.name) {
    case 'init': {
      const n = touches.length
      const name: Name =
        n === 1 ? 'one_touch_down' : n === 2 ? 'two_touches_down' : n === 3 ? 'three_touches_down' : 'many_touches_down'
      return { state: { ...state, name, touches: stored }, actions: [] }
    }
    case 'one_touch_down': {
      const n = touches.length
      const name: Name = n === 1 ? 'two_touches_down' : n === 2 ? 'three_touches_down' : 'many_touches_down'
      return { state: { ...state, name, touches: stored }, actions: [] }
    }
    case 'will_left_click':
      if (touches.length === 1) {
        // Second tap arrived in time: no left click, start a tap-drag.
        return {
          state: { ...state, name: 'one_tap_dragging', waitingForTimer: false, touches: stored },
          actions: [{ type: 'cancel_timer' }],
        }
      }
      return { state: { ...state, touches: stored }, actions: [] }
    default:
      return { state: { ...state, touches: stored }, actions: [] }
  }
}

function touchEnd(state: State, touches: Touch[]): Step {
  const inTime = touchInTime(touches, state.touches)
  const remaining = deleteTouches(state.touches, touches)
  // The Elixir app left the state as is when a gesture ran out of time; once no
  // finger is left that strands the machine, so go back to init then.
  const notInTime = (): Step =>
    remaining.size === 0
      ? { state: reset(state, remaining), actions: [] }
      : { state: { ...state, touches: remaining }, actions: [] }

  switch (state.name) {
    case 'one_touch_down':
      if (!inTime) return notInTime()
      return {
        state: { ...state, name: 'will_left_click', waitingForTimer: true, touches: remaining },
        actions: [{ type: 'set_timer', ms: leftClickDelay }],
      }
    case 'one_tap_dragging':
      if (!inTime) return notInTime()
      return { state: { ...state, name: 'init', touches: remaining }, actions: [{ type: 'double_click' }] }
    case 'two_touches_down':
      if (inTime && touches.length === 2)
        return { state: { ...state, name: 'init', touches: remaining }, actions: [{ type: 'right_click' }] }
      if (inTime && touches.length === 1)
        return { state: { ...state, name: 'one_tap_and_one_touch_down', touches: remaining }, actions: [] }
      return notInTime()
    case 'one_tap_and_one_touch_down':
      if (inTime && touches.length === 1)
        return { state: { ...state, name: 'init', touches: remaining }, actions: [{ type: 'right_click' }] }
      return { state: reset(state, remaining), actions: [] }
    case 'one_tap_dragged':
    case 'dragged':
      return { state: { ...state, name: 'init', touches: remaining }, actions: [{ type: 'stop_dragging' }] }
    default:
      return { state: reset(state, remaining), actions: [] }
  }
}

function touchCancel(state: State, touches: Touch[]): Step {
  const remaining = deleteTouches(state.touches, touches)
  if (state.name === 'one_tap_dragged' || state.name === 'dragged')
    return { state: { ...state, name: 'init', touches: remaining }, actions: [{ type: 'stop_dragging' }] }
  return { state: reset(state, remaining), actions: [] }
}

function touchMove(state: State, touches: Touch[]): Step {
  const { dx, dy } = avgDelta(touches, state.touches)
  const stored = putTouches(state.touches, touches)

  if (state.name === 'one_tap_dragging' && touches.length === 1)
    return {
      state: { ...state, name: 'one_tap_dragged', touches: stored },
      actions: [{ type: 'start_dragging' }, { type: 'drag', dx, dy }],
    }
  if (state.name === 'one_tap_dragged' && touches.length === 1)
    return { state: { ...state, touches: stored }, actions: [{ type: 'drag', dx, dy }] }
  if (state.touches.size === 3) {
    const drag: Action = { type: 'drag', dx, dy }
    return {
      state: { ...state, name: 'dragged', touches: stored },
      actions: state.name === 'dragged' ? [drag] : [{ type: 'start_dragging' }, drag],
    }
  }
  const type = state.touches.size === 2 ? 'scroll' : 'move'
  return { state: { ...state, name: 'moved', touches: stored }, actions: [{ type, dx, dy }] }
}

function reset(state: State, touches: ReadonlyMap<number, Touch>): State {
  return { ...state, name: 'init', waitingForTimer: false, touches }
}

/** Every lifted touch was last updated less than clickMaxTime ago. */
function touchInTime(touches: Touch[], stored: ReadonlyMap<number, Touch>): boolean {
  let maxDt = 0
  for (const t of touches) {
    const prev = stored.get(t.id)
    if (!prev) return false
    maxDt = Math.max(maxDt, t.ts - prev.ts)
  }
  return maxDt < clickMaxTime
}

/** Average movement of `touches` since last seen, truncated to integers. */
function avgDelta(touches: Touch[], stored: ReadonlyMap<number, Touch>): { dx: number; dy: number } {
  if (touches.length === 0) return { dx: 0, dy: 0 }
  let sx = 0
  let sy = 0
  for (const t of touches) {
    const prev = stored.get(t.id) ?? t
    sx += t.x - prev.x
    sy += t.y - prev.y
  }
  return { dx: Math.trunc(sx / touches.length), dy: Math.trunc(sy / touches.length) }
}

function putTouches(stored: ReadonlyMap<number, Touch>, touches: Touch[]): Map<number, Touch> {
  const next = new Map(stored)
  for (const t of touches) next.set(t.id, t)
  return next
}

function deleteTouches(stored: ReadonlyMap<number, Touch>, touches: Touch[]): Map<number, Touch> {
  const next = new Map(stored)
  for (const t of touches) next.delete(t.id)
  return next
}
