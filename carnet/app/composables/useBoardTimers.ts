import { onMounted, onUnmounted, reactive, ref, watch } from 'vue'
import { type BoardWidget, timerSeconds } from '#shared/board-layout'

type TimerState = { until: number } | { pausedMs: number }
type WatchState = { since: number } | { elapsedMs: number }

/**
 * Clock, timers and stopwatches of the class screen. Their state lives only in this page,
 * so a saved screen always starts from its configured durations.
 *
 * The clock moves each second only while a module shows seconds or a timer runs, otherwise at
 * each minute, and it stops while the page is hidden.
 */
export function useBoardTimers(showsSeconds: () => boolean) {
  const now = ref(new Date())
  const timers = reactive(new Map<string, TimerState>())
  const watches = reactive(new Map<string, WatchState>())
  let tick: ReturnType<typeof setTimeout> | undefined

  function elapsedMs(widget: BoardWidget, time: number) {
    const state = watches.get(widget.id)
    if (!state) {
      return 0
    }
    return 'since' in state ? time - state.since : state.elapsedMs
  }
  function remainingMs(widget: BoardWidget, time: number) {
    const state = timers.get(widget.id)
    if (!state) {
      return timerSeconds(widget) * 1000
    }
    return 'until' in state ? Math.max(0, state.until - time) : state.pausedMs
  }

  /** Redraw now, then wait for the next visible change of a clock, timer or stopwatch. */
  function update(time = Date.now()) {
    clearTimeout(tick)
    now.value = new Date(time)
    if (document.hidden) {
      return
    }
    const live = [...timers.values()].some(state => 'until' in state && state.until > time)
      || [...watches.values()].some(state => 'since' in state)
    let delay = live || showsSeconds() ? 1000 - time % 1000 : 60_000 - time % 60_000
    for (const state of timers.values()) {
      if ('until' in state && state.until > time) {
        delay = Math.min(delay, (state.until - time) % 1000 || 1000)
      }
    }
    for (const state of watches.values()) {
      if ('since' in state) {
        delay = Math.min(delay, 1000 - (time - state.since) % 1000)
      }
    }
    tick = setTimeout(update, delay)
  }
  const resume = () => update()
  onMounted(() => {
    // Saved modules may arrive after mount. Reschedule immediately when a clock gains or loses seconds.
    watch(showsSeconds, resume, { immediate: true })
    document.addEventListener('visibilitychange', resume)
  })
  onUnmounted(() => {
    clearTimeout(tick)
    document.removeEventListener('visibilitychange', resume)
  })

  /** Whether a timer counts down or a stopwatch counts up. */
  function running(widget: BoardWidget) {
    if (widget.type === 'stopwatch') {
      const watch = watches.get(widget.id)
      return !!watch && 'since' in watch
    }
    const state = timers.get(widget.id)
    return !!state && 'until' in state && state.until > now.value.getTime()
  }
  /** Time shown by a timer or stopwatch, as m:ss or h:mm:ss. */
  function duration(widget: BoardWidget) {
    const time = now.value.getTime()
    const n = widget.type === 'stopwatch' ? Math.floor(elapsedMs(widget, time) / 1000) : Math.ceil(remainingMs(widget, time) / 1000)
    const seconds = String(n % 60).padStart(2, '0')
    if (n < 3600) {
      return Math.floor(n / 60) + ':' + seconds
    }
    return Math.floor(n / 3600) + ':' + String(Math.floor(n / 60) % 60).padStart(2, '0') + ':' + seconds
  }
  /** Start or pause a timer or stopwatch. */
  function toggle(widget: BoardWidget) {
    const time = Date.now()
    if (widget.type === 'stopwatch') {
      const state = watches.get(widget.id)
      watches.set(widget.id, state && 'since' in state
        ? { elapsedMs: time - state.since }
        : { since: time - elapsedMs(widget, time) })
      update(time)
      return
    }
    const ms = remainingMs(widget, time)
    if (ms <= 0) {
      return
    }
    const state = timers.get(widget.id)
    timers.set(widget.id, state && 'until' in state ? { pausedMs: ms } : { until: time + ms })
    update(time)
  }
  /** Adjust the live deadline or paused balance, stopping at zero and retaining the saved duration. */
  function adjust(widget: BoardWidget, seconds: number) {
    const time = Date.now()
    const state = timers.get(widget.id)
    const remaining = Math.max(0, remainingMs(widget, time) + seconds * 1000)
    timers.set(widget.id, remaining > 0 && state && 'until' in state && state.until > time
      ? { until: time + remaining }
      : { pausedMs: remaining })
    update(time)
  }
  /** Return a timer or stopwatch to its configured start. */
  function reset(id: string) {
    timers.delete(id)
    watches.delete(id)
  }
  /** Forget every running timer, when another screen is opened. */
  function clear() {
    timers.clear()
    watches.clear()
  }
  return { now, running, duration, toggle, adjust, reset, clear }
}
