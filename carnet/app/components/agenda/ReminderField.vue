<script setup lang="ts">
const minutes = defineModel<number | undefined>()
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
function select(event: Event) {
  const value = (event.target as HTMLSelectElement).value
  custom.value = value === 'custom'
  if (custom.value) update()
  else minutes.value = value === '' ? undefined : Number(value)
}
</script>

<template>
  <div class="reminder-field">
    <label>Rappel sur le téléphone
      <select
        :value="custom ? 'custom' : (minutes ?? '')"
        @change="select"
      >
        <option value="">Aucun rappel</option>
        <option
          v-for="[n, label] in choices"
          :key="n"
          :value="n"
        >{{ label }}</option>
        <option value="custom">Délai personnalisé…</option>
      </select>
    </label>
    <div
      v-if="custom"
      class="field-row"
    >
      <label>Délai avant l’événement<input
        v-model.number="amount"
        type="number"
        min="1"
        :max="43200 / unit"
        step="1"
        required
        @input="update"
      ></label>
      <label>Unité<select
        v-model.number="unit"
        @change="update"
      >
        <option :value="1">Minutes</option>
        <option :value="60">Heures</option>
        <option :value="1440">Jours</option>
      </select></label>
    </div>
  </div>
</template>

<style scoped lang="scss">
.reminder-field {
  display: grid;
  gap: .75rem;
}
</style>
