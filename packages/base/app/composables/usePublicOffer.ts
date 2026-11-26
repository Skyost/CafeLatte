/** Whether the synchronised notebook can be opened on this instance, as both applications explain it. */
export type OfferStatus = 'loading' | 'error' | 'closed' | 'unavailable' | 'open'

const notices: Partial<Record<OfferStatus, string>> = {
  error: 'Les informations du carnet sont momentanément indisponibles.',
  closed: 'La connexion par e-mail est désactivée sur ce serveur.',
  unavailable: 'La formule synchronisée est temporairement indisponible.'
}

/** Read the synchronised offer once, with the price and the explanation shown by the pricing and sign-up pages. */
export function usePublicOffer() {
  const { data: instance, error, refresh } = usePublicInstance()
  const paid = computed(() => instance.value?.offer.mode === 'revenuecat')
  const status = computed<OfferStatus>(() => {
    if (!instance.value) return error.value ? 'error' : 'loading'
    if (!instance.value.emailLogin) return 'closed'
    return instance.value.offer.available ? 'open' : 'unavailable'
  })
  // The price can be read as soon as the offer is available, even when sign-up is closed.
  const price = computed(() => {
    const offer = instance.value?.offer
    if (!offer?.available) return null
    return offer.mode === 'free' ? 'Gratuit' : offer.amount || 'Tarif affiché avant paiement'
  })
  const period = computed(() => (paid.value && instance.value?.offer.amount && instance.value.offer.period) || null)
  const notice = computed(() => notices[status.value] ?? null)
  return { instance, error, refresh, paid, status, price, period, notice }
}
