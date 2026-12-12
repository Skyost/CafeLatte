/** Return keyboard focus to the opener after a modal editor closes, including after a refresh. */
export function useEditorFocus(open: () => boolean) {
  watch(open, (visible, _, onCleanup) => {
    if (!visible || !(document.activeElement instanceof HTMLElement)) {
      return
    }
    const trigger = document.activeElement
    const lessons = Array.from(document.querySelectorAll<HTMLElement>('[data-lesson-id]'))
    const index = lessons.indexOf(trigger)
    onCleanup(() => {
      void nextTick(() => {
        if (document.activeElement !== document.body || document.querySelector('[aria-modal=true]')) {
          return
        }
        // A deletion removes the opener. Prefer the next lesson, then the previous one.
        const target = trigger.isConnected ? trigger : index < 0 ? undefined : lessons[index + 1] ?? lessons[index - 1]
        const fallback = document.getElementById('work-content')
        if (target?.isConnected && target !== document.body) {
          target.focus()
        }
        else {
          fallback?.focus()
        }
      })
    })
  })
}
