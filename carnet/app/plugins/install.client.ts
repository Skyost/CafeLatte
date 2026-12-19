interface InstallPrompt extends Event {
  prompt(): Promise<{ outcome: 'accepted' | 'dismissed' }>
}

/** Capture the browser invitation even when Mon compte is opened later. */
export default defineNuxtPlugin(() => {
  const prompt = shallowRef<InstallPrompt>()
  const standalone = window.matchMedia('(display-mode: standalone)')
  const installed = ref(standalone.matches || !!(navigator as Navigator & { standalone?: boolean }).standalone)
  window.addEventListener('beforeinstallprompt', (event) => {
    event.preventDefault()
    prompt.value = event as InstallPrompt
    installed.value = false
  })
  window.addEventListener('appinstalled', () => {
    prompt.value = undefined
    installed.value = true
  })
  async function install() {
    const invitation = prompt.value
    prompt.value = undefined
    if (invitation && (await invitation.prompt()).outcome === 'accepted') {
      installed.value = true
    }
  }
  return { provide: { installation: { prompt, installed, install } } }
})
