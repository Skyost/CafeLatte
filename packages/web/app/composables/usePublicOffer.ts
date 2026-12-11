import { annualOfferQuote, type BillingCycle } from '@cafe-latte/web/instance'

/**
 * Availability of **account sign-up**. The device-only notebook is independent.
 * `loading` and `error` apply before settings are available. With a response,
 * disabled email login takes precedence (`closed`), then billing readiness
 * distinguishes `unavailable` from `open`.
 */
export type OfferStatus = 'loading' | 'error' | 'closed' | 'unavailable' | 'open'

const notices: Partial<Record<OfferStatus, string>> = {
  error: 'Les informations du carnet sont momentanément indisponibles.',
  closed: 'La connexion par e-mail est désactivée sur ce serveur.',
  unavailable: 'La formule synchronisée est temporairement indisponible.'
}

/**
 * Derive signup status and price labels from the shared public instance response.
 * An available offer can still advertise its price when sign-in is closed.
 * If a paid offer omits an amount, the UI directs the teacher to checkout for
 * the price. A period is shown only when the paid offer includes an amount.
 *
 * @param initialCycle - Optional selection forwarded by the public pricing page.
 * @returns Reactive status, labels and the underlying request’s data, error and
 * retry function. This composable makes no account-level entitlement check.
 */
export function usePublicOffer(initialCycle: BillingCycle = 'monthly') {
  const { data: instance, error, refresh } = usePublicInstance()
  const paid = computed(() => instance.value?.offer?.mode === 'revenuecat')
  const requested = ref<BillingCycle>(initialCycle)
  const hasAnnual = computed(() => !!(paid.value && instance.value?.offer?.available && instance.value.offer.annualAmount))
  const annualQuote = computed(() => annualOfferQuote(instance.value?.offer))
  const cycle = computed<BillingCycle>({
    get: () => hasAnnual.value ? requested.value : 'monthly',
    set: (value) => { requested.value = value }
  })
  const status = computed<OfferStatus>(() => {
    if (!instance.value) {
      return error.value ? 'error' : 'loading'
    }
    if (!instance.value.offer) {
      return 'error'
    }
    if (!instance.value.emailLogin) {
      return 'closed'
    }
    return instance.value.offer.available ? 'open' : 'unavailable'
  })
  // The price can be read as soon as the offer is available, even when sign-up is closed.
  const price = computed(() => {
    const offer = instance.value?.offer
    if (!offer?.available) {
      return null
    }
    if (cycle.value === 'annual' && offer.annualAmount) {
      return offer.annualAmount
    }
    return offer.mode === 'free' ? 'Gratuit' : offer.amount || 'Tarif affiché avant paiement'
  })
  const period = computed(() => cycle.value === 'annual' ? 'par an' : (paid.value && instance.value?.offer?.amount && instance.value.offer.period) || null)
  const notice = computed(() => notices[status.value] ?? null)
  return { instance, error, refresh, paid, status, cycle, hasAnnual, annualQuote, price, period, notice }
}
