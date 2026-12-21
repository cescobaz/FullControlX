import { useEffect, useRef, useState } from 'preact/hooks'
import type { FcxClient } from '../fcx'
import { type Action, type State, type Touch, type TouchEventName, handleTimer, handleTouch, initialState } from '../trackpad'

const dotSize = 128

/** Runs gesture actions: mouse commands go to the server, timers stay here. */
function useGestures(client: FcxClient) {
  const state = useRef<State>(initialState)
  const timer = useRef<number | undefined>(undefined)

  const run = (actions: Action[]) => {
    for (const a of actions) {
      switch (a.type) {
        case 'move':
          if (a.dx || a.dy) client.send('mouse_move', a.dx, a.dy)
          break
        case 'drag':
          if (a.dx || a.dy) client.send('mouse_drag', a.dx, a.dy)
          break
        case 'scroll':
          if (a.dx || a.dy) client.send('mouse_scroll_wheel', a.dx, a.dy)
          break
        case 'left_click':
          client.send('mouse_left_click')
          break
        case 'double_click':
          client.send('mouse_double_click')
          break
        case 'right_click':
          client.send('mouse_right_click')
          break
        case 'start_dragging':
          client.send('mouse_left_down')
          break
        case 'stop_dragging':
          client.send('mouse_left_up')
          break
        case 'set_timer':
          clearTimeout(timer.current)
          timer.current = setTimeout(() => {
            timer.current = undefined
            const step = handleTimer(state.current)
            state.current = step.state
            run(step.actions)
          }, a.ms)
          break
        case 'cancel_timer':
          clearTimeout(timer.current)
          timer.current = undefined
          break
      }
    }
  }

  useEffect(() => () => clearTimeout(timer.current), [])

  return (event: TouchEventName, touches: Touch[]) => {
    const step = handleTouch(state.current, event, touches)
    state.current = step.state
    run(step.actions)
  }
}

export function TrackpadPage({ client }: { client: FcxClient }) {
  const pad = useRef<HTMLDivElement>(null)
  const [dots, setDots] = useState<Array<{ id: number; x: number; y: number }>>([])
  const onGesture = useGestures(client)
  const onGestureRef = useRef(onGesture)
  onGestureRef.current = onGesture

  useEffect(() => {
    const el = pad.current!
    const handler = (ev: TouchEvent) => {
      ev.preventDefault()
      ev.stopPropagation()
      const rect = el.getBoundingClientRect()
      const ts = Date.now()
      const touches: Touch[] = Array.from(ev.changedTouches, (t) => ({
        id: t.identifier,
        ts,
        x: t.clientX - rect.left,
        y: t.clientY - rect.top,
      }))
      onGestureRef.current(ev.type as TouchEventName, touches)
      setDots(
        Array.from(ev.touches, (t) => ({ id: t.identifier, x: t.clientX - rect.left, y: t.clientY - rect.top })),
      )
    }
    const events = ['touchstart', 'touchmove', 'touchend', 'touchcancel'] as const
    for (const e of events) el.addEventListener(e, handler, { passive: false })
    return () => {
      for (const e of events) el.removeEventListener(e, handler)
    }
  }, [])

  return (
    <div class="h-full">
      <div class="w-full h-full flex flex-col items-center justify-center">
        <div class="p-4">
          <p><span class="font-semibold">Left click</span>: one tap</p>
          <p><span class="font-semibold">Right click</span>: one tap with two fingers</p>
          <p><span class="font-semibold">Scroll</span>: drag with two fingers</p>
          <p><span class="font-semibold">Drag</span>: one tap and drag or drag with three fingers</p>
        </div>
      </div>
      <div ref={pad} class="absolute left-0 top-0 h-full w-full overflow-hidden">
        {dots.map((d) => (
          <div
            key={d.id}
            class="absolute rounded-full bg-blue-900 opacity-60 pointer-events-none"
            // Preact 11 does not add "px" to numbers: spell it out.
            style={{
              width: `${dotSize}px`,
              height: `${dotSize}px`,
              left: `${d.x - dotSize / 2}px`,
              top: `${d.y - dotSize / 2}px`,
            }}
          />
        ))}
      </div>
    </div>
  )
}
