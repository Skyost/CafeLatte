<script setup lang="ts">
import { CreditCard, RefreshCw } from '@lucide/vue'

type BillingAction = 'load' | 'refresh' | 'checkout' | 'portal'
type BillingStatus = { enabled: boolean, active: boolean, exempt?: boolean }
const { purchase } = useNotebookBilling()
const { cycle, hasAnnual, annualQuote, price, period } = usePublicOffer()
const { accountRequest } = useWorkspace()
const status = ref<BillingStatus>()
const pending = ref<BillingAction>()
const error = ref('')
const checked = ref(false)

async function run(action: BillingAction = 'load') {
  if (pending.value) {
    return
  }
  pending.value = action
  error.value = ''
  checked.value = false
  try {
    if (action === 'checkout' && !await purchase(cycle.value)) {
      return
    }
    const readStatus = action === 'load' || action === 'checkout'
    const result = await accountRequest<BillingStatus & { url?: string }>(
      readStatus ? 'billing' : 'billing/' + action, readStatus ? 'GET' : 'POST')
    if (result.url) {
      location.assign(result.url)
    }
    else {
      status.value = result
      checked.value = action === 'refresh'
    }
  }
  catch (e) {
    error.value = e instanceof Error ? e.message : 'Service indisponible.'
  }
  finally {
    pending.value = undefined
  }
}
onMounted(() => run(new URLSearchParams(location.search).get('subscription') === 'return' ? 'refresh' : 'load'))
</script>

<template>
  <section
    v-if="status?.enabled || status?.exempt || error || pending === 'refresh'"
    class="account-card"
    aria-labelledby="billing-title"
  >
    <AccountActionRow>
      <h2 id="billing-title">
        <CreditCard :size="20" />Abonnement
      </h2>
      <p
        v-if="status?.exempt"
        role="status"
      >
        Accès offert par ce serveur.
      </p>
      <p
        v-else-if="status?.enabled"
        role="status"
      >
        <template v-if="status.active">
          Votre abonnement est actif.
        </template>
        <template v-else-if="checked">
          Aucun abonnement actif trouvé pour ce compte pour le moment.
        </template>
        <template v-else>
          L’abonnement contribue aux frais du serveur qui héberge et synchronise votre carnet.
        </template>
      </p>
      <BillingPlanQuote
        v-if="status?.enabled && !status.active && price && (hasAnnual || period)"
        v-model="cycle"
        :has-annual="hasAnnual"
        :price="price"
        :period="period"
        :annual-quote="annualQuote"
        :disabled="!!pending"
      />
      <template
        v-if="!status?.exempt"
        #actions
      >
        <Button
          v-if="status?.enabled"
          type="button"
          variant="outlined"
          :disabled="!!pending"
          @click="run(status.active ? 'portal' : 'checkout')"
        >
          {{ status.active ? 'Gérer l’abonnement' : 'Consulter l’offre' }}
        </Button>
        <Button
          v-if="!status?.active"
          type="button"
          variant="outlined"
          :disabled="!!pending"
          @click="run('refresh')"
        >
          <RefreshCw :size="16" />{{ pending === 'refresh' ? 'Vérification en cours…' : 'Vérifier le paiement' }}
        </Button>
      </template>
    </AccountActionRow>
    <LatteMessage
      v-if="error"
      severity="error"
    >
      {{ error }}
    </LatteMessage>
  </section>
</template>
