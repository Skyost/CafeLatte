<script setup lang="ts">
const minutes = defineModel<number | undefined>()
const { siteOrigin } = useAppConfig()
const hintId = useId()
const choices = [
  [0, 'À l’heure prévue'],
  [5, '5 minutes avant'],
  [10, '10 minutes avant'],
  [15, '15 minutes avant'],
  [30, '30 minutes avant'],
  [60, '1 heure avant'],
  [1440, 'La veille'],
  [4320, '3 jours avant']
] as const
const custom = ref(minutes.value != null && !choices.some(([n]) => n === minutes.value))
const unit = ref(1)
const amount = ref<number | string>(custom.value ? minutes.value! : 2)
function update() {
  minutes.value = amount.value === '' ? undefined : Number(amount.value) * unit.value
}
const options: { label: string, value: number | string }[] = [
  { label: 'Aucun rappel', value: '' },
  ...choices.map(([value, label]) => ({ label, value })),
  { label: 'Délai personnalisé…', value: 'custom' }
]
const units = [
  { label: 'Minutes', value: 1 },
  { label: 'Heures', value: 60 },
  { label: 'Jours', value: 1440 }
]
function select(value: number | string) {
  custom.value = value === 'custom'
  if (custom.value) {
    update()
  }
  else {
    minutes.value = value === '' ? undefined : Number(value)
  }
}
</script>

<template>
  <div class="reminder-field">
    <LatteSelect
      :model-value="custom ? 'custom' : (minutes ?? '')"
      label="Rappel sur le téléphone"
      :options="options"
      :describedby="hintId"
      @update:model-value="select"
    />
    <div
      v-if="custom"
      class="field-row"
    >
      <label>Délai avant l’événement<InputText
        :model-value="String(amount)"
        type="number"
        min="1"
        :max="43200 / unit"
        step="1"
        required
        @update:model-value="amount = $event ?? ''; update()"
      /></label>
      <LatteSelect
        v-model="unit"
        label="Unité"
        :options="units"
        @update:model-value="update"
      />
    </div>
    <small
      :id="hintId"
      class="reminder-hint"
    >
      Pour recevoir vos rappels, synchronisez votre carnet avec
      <a
        v-if="siteOrigin"
        :href="siteOrigin + '/#application-mobile'"
        target="_blank"
        rel="noopener"
      >l’application mobile Café Latte</a><template v-else>l’application mobile Café Latte</template>.
    </small>
  </div>
</template>

<style scoped lang="scss">
.reminder-field {
  display: grid;
  gap: var(--space-3);
}

.reminder-hint {
  color: var(--muted);
  line-height: 1.5;

  a {
    color: var(--roast-dark);
    text-decoration: underline;
    text-underline-offset: .15em;
  }
}
</style>
