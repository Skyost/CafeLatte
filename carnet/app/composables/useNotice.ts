import { errorText } from '~/utils/planner'

/** A short message shown at the bottom of the notebook, optionally with one action such as Annuler. */
export interface Notice {
  /** Feedback shown after an operation in the current notebook. */
  text: string
  /** Selects the toast icon and whether assistive technology announces an error. Progress stays until replaced. */
  tone: 'success' | 'info' | 'error' | 'progress'
  /** Optional command offered alongside the message, such as undoing a deletion. */
  action?: { label: string, run: () => Promise<unknown> | unknown }
}

const notice = shallowRef<Notice>()
let timer: ReturnType<typeof setTimeout> | undefined

/** Show the notebook's toast from any view. A message with an action stays longer so it can be used. */
export function useNotice() {
  function dismiss() {
    clearTimeout(timer)
    notice.value = undefined
  }
  function tell(text: string, tone: Notice['tone'] = 'success', action?: Notice['action']) {
    clearTimeout(timer)
    notice.value = { text, tone, action }
    timer = setTimeout(dismiss, action ? 9000 : 6000)
  }
  /** Show an operation in progress until the next message replaces it. */
  function working(text: string) {
    clearTimeout(timer)
    notice.value = { text, tone: 'progress' }
  }
  /** Announce a deletion and offer to bring the entry back. */
  function deleted(text: string, id: string) {
    const { undoRemove } = useWorkspace()
    tell(text, 'success', {
      label: 'Annuler',
      async run() {
        try {
          await undoRemove(id)
          tell('Suppression annulée.')
        }
        catch (error) {
          tell(errorText(error), 'error')
        }
      }
    })
  }
  return { notice, tell, working, dismiss, deleted }
}
