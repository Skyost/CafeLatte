/** One pending question at a time, answered by the LatteConfirm dialog mounted in the notebook. */
export interface ConfirmRequest {
  /** Dialog heading naming the operation to confirm. */
  title: string
  /** Optional details displayed before the confirmation choices. */
  message?: string
  /** Label of the button that carries out the action. */
  confirm: string
  /** Label of the button that keeps things as they are. */
  cancel?: string
  /** Present the action as destructive. */
  danger?: boolean
  /** Initially focus the safe choice for irreversible operations. */
  focusCancel?: boolean
  /** Complete this request with the user’s choice and release the pending dialog. */
  answer: (accepted: boolean) => void
}

const current = shallowRef<ConfirmRequest>()

/** Ask a question in the notebook's own dialog instead of the browser's confirm box. */
export function useAsk() {
  function ask(request: Omit<ConfirmRequest, 'answer'>) {
    current.value?.answer(false)
    return new Promise<boolean>((resolve) => {
      const pending: ConfirmRequest = {
        ...request,
        answer(accepted) {
          if (current.value === pending) {
            current.value = undefined
          }
          resolve(accepted)
        }
      }
      current.value = pending
    })
  }
  return { ask, current }
}
