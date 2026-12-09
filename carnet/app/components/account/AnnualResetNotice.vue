<script setup lang="ts">
import { NuxtLink } from '#components'
import { Archive } from '@lucide/vue'

const { data } = usePublicInstance()
const dayMonth = new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'long', timeZone: 'UTC' })
const deadline = computed(() => {
  const reset = data.value?.annualReset
  return reset?.enabled && reset.noticeDate ? dayMonth.format(new Date(reset.noticeDate)) : ''
})
</script>

<template>
  <aside
    v-if="deadline"
    class="summer-notice"
  >
    <Archive
      :size="21"
      aria-hidden="true"
    />
    <div>
      <strong>Pensez à sauvegarder votre année</strong>
      <p>Le {{ deadline }}, les séances et tâches datées de l’année écoulée seront effacées. Vos fiches de séance et leurs documents seront conservés.</p>
      <Button
        :as="NuxtLink"
        variant="link"
        to="/carnet/compte#sauvegarde"
      >
        Sauvegarder mon carnet
      </Button>
    </div>
  </aside>
</template>

<style scoped lang="scss">
.summer-notice {
  display: flex;
  align-items: flex-start;
  gap: var(--space-3);
  padding: var(--space-4) var(--space-5);
  margin-bottom: var(--space-5);
  background: var(--foam);
  border-inline-start: 3px solid var(--caramel);
  border-radius: var(--radius-md);

  svg {
    flex-shrink: 0;
  }

  p {
    margin: var(--space-1) 0;
  }
}
</style>
