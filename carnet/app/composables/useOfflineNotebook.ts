/** Install the public shell for both modes. Only a local notebook can open offline. */
export function useOfflineNotebook(mode: Ref<string>) {
  const availability = ref('Sur cet appareil')
  if (import.meta.client && !import.meta.dev) {
    async function prepare() {
      if (mode.value !== 'local' && mode.value !== 'account') {
        return
      }
      availability.value = 'Préparation hors ligne…'
      try {
        const registration = await navigator.serviceWorker.register('/carnet-offline.js', { updateViaCache: 'none' })
        const worker = registration.active || registration.installing || registration.waiting
        if (!worker) {
          throw Error('Installation interrompue')
        }
        const update = () => {
          if (worker.state === 'activated' || worker.state === 'redundant') {
            worker.removeEventListener('statechange', update)
            availability.value = worker.state === 'activated' ? 'Disponible hors ligne' : 'Hors ligne indisponible'
          }
        }
        worker.addEventListener('statechange', update)
        update()
      }
      catch {
        availability.value = 'Hors ligne indisponible'
      }
    }
    watch(mode, prepare, { immediate: true })
    onMounted(() => window.addEventListener('online', prepare))
    onUnmounted(() => window.removeEventListener('online', prepare))
  }
  return availability
}
