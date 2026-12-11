import type { BillingCycle } from '@cafe-latte/web/instance'

/** Start the French checkout for the signed-in account and recheck access on the server. */
export function useNotebookBilling() {
  const { accountRequest, email } = useWorkspace()
  const purchasing = useState('notebook-purchase', () => false)
  async function purchase(cycle: BillingCycle) {
    if (purchasing.value) {
      return false
    }
    purchasing.value = true
    try {
      const address = email.value
      const { appUserId, webKey } = await accountRequest<{ appUserId: string, webKey: string }>('billing/checkout', 'POST')
      const { Purchases, PurchasesError, ErrorCode } = await import('@revenuecat/purchases-js')
      const sdk = Purchases.configure({ apiKey: webKey, appUserId })
      try {
        const pkg = (await sdk.getOfferings()).current?.[cycle]
        if (!pkg) {
          throw new Error(cycle === 'annual'
            ? 'La formule annuelle est indisponible pour le moment.'
            : 'La formule mensuelle est indisponible pour le moment.')
        }
        await sdk.purchase({ rcPackage: pkg, customerEmail: address || undefined, selectedLocale: 'fr' })
      }
      catch (error) {
        if (error instanceof PurchasesError && error.errorCode === ErrorCode.UserCancelledError) {
          return false
        }
        throw error
      }
      finally {
        sdk.close()
      }
      const result = await accountRequest<{ active: boolean }>('billing/refresh', 'POST')
      if (!result.active) {
        throw new Error('Paiement en cours de confirmation. Actualisez votre abonnement dans Mon compte.')
      }
      return true
    }
    finally {
      purchasing.value = false
    }
  }
  return { purchase }
}
