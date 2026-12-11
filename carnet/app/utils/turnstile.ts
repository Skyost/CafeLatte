interface ChallengeWidget {
  render: (target: HTMLElement, options: {
    'sitekey': string
    'action': string
    'appearance': 'interaction-only'
    'callback': (token: string) => void
    'expired-callback': () => void
    'error-callback': () => void
  }) => string
  remove: (id: string) => void
}
declare global {
  interface Window {
    turnstile?: ChallengeWidget
  }
}
let loading: Promise<ChallengeWidget> | undefined

/** Load Cloudflare's API only on an instance and screen that uses the challenge. */
export function loadTurnstile(): Promise<ChallengeWidget> {
  if (window.turnstile) {
    return Promise.resolve(window.turnstile)
  }
  loading ??= new Promise<ChallengeWidget>((resolve, reject) => {
    const script = document.createElement('script')
    function failed() {
      clearTimeout(timer)
      script.remove()
      reject(new Error('Impossible de charger la vérification anti-robot.'))
    }
    const timer = setTimeout(failed, 15000)
    script.async = true
    script.src = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit'
    script.onload = () => {
      clearTimeout(timer)
      if (window.turnstile) {
        resolve(window.turnstile)
      }
      else {
        failed()
      }
    }
    script.onerror = failed
    document.head.appendChild(script)
  }).catch((error: unknown) => {
    loading = undefined
    throw error
  })
  return loading
}
