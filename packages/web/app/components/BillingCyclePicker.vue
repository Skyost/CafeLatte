<script setup lang="ts">
import type { BillingCycle } from '@cafe-latte/web/instance'

defineProps<{
  /** Absolute saving compared with twelve monthly payments, in the advertised currency. */
  saving?: string
}>()
const model = defineModel<BillingCycle>({ required: true })
const options = [
  { label: 'Mensuel', value: 'monthly' },
  { label: 'Annuel', value: 'annual' }
]
</script>

<template>
  <SelectButton
    v-model="model"
    :options="options"
    option-label="label"
    option-value="value"
    :allow-empty="false"
    aria-label="Périodicité de l’abonnement"
  >
    <template #option="{ option }">
      <span class="cycle-label">{{ option.label }}
        <span
          v-if="option.value === 'annual' && saving"
          class="cycle-saving"
        ><span aria-hidden="true">−{{ saving }}</span><span class="sr-only">{{ saving }} d’économie par an</span></span>
      </span>
    </template>
  </SelectButton>
</template>

<style scoped lang="scss">
.cycle-label {
  display: inline-flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: center;
  gap: var(--space-1) var(--space-2);
}

.cycle-saving {
  padding: .18em .55em;
  border-radius: var(--radius-xs);
  background: var(--accent-tint);
  color: var(--espresso);
  font-size: var(--text-xs);
  font-weight: var(--weight-bold);
  line-height: 1.35;
  white-space: nowrap;
  font-variant-numeric: tabular-nums;
}
</style>
