<script setup lang="ts">
import { Trash2 } from '@lucide/vue'
import { errorText } from '~/utils/planner'

const { mode, email, eraseNotebook, acknowledgeError, busy } = useWorkspace()
const { data: instance } = usePublicInstance()
const local = computed(() => mode.value === 'local')
const label = computed(() => local.value ? 'Supprimer le carnet local' : 'Supprimer mon compte')
const { ask } = useAsk()
const issue = ref('')

async function confirm() {
  const owner = local.value ? 'local' : email.value
  const details = local.value
    ? 'Toutes les données de ce carnet local seront effacées de ce navigateur.'
    : 'Les données du compte ' + owner + ' seront effacées et ses sessions seront révoquées.'
  const billing = !local.value && instance.value?.offer?.mode === 'revenuecat'
    ? '\n\nSi vous avez un abonnement, résiliez-le auprès du service d’achat pour arrêter les prélèvements.'
    : ''
  issue.value = ''
  if (!await ask({
    title: label.value,
    message: details + ' Cette action est définitive. Pour conserver une copie, sauvegardez d’abord votre carnet.' + billing,
    confirm: 'Supprimer définitivement',
    danger: true,
    focusCancel: true
  })) {
    return
  }
  try {
    await eraseNotebook(owner)
  }
  catch (error) {
    acknowledgeError(error)
    issue.value = errorText(error)
  }
}
</script>

<template>
  <section class="account-card account-deletion">
    <h2>
      <Trash2
        :size="20"
        aria-hidden="true"
      />{{ local ? 'Suppression du carnet local' : 'Suppression du compte' }}
    </h2>
    <p>{{ local ? 'Effacer les fiches, brouillons et fichiers de ce carnet dans ce navigateur.' : 'Effacer votre carnet sur ce serveur, ses fichiers et ses liaisons PRONOTE.' }}</p>
    <Button
      :disabled="busy"
      severity="danger"
      variant="link"
      @click="confirm"
    >
      {{ label }}
    </Button>
    <LatteMessage
      v-if="issue"
      severity="error"
    >
      {{ issue }}
    </LatteMessage>
  </section>
</template>

<style scoped lang="scss">
.account-card.account-deletion {
  flex-flow: row wrap;
  align-items: center;
  justify-content: space-between;
}
</style>
