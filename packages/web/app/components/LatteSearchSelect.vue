<script setup lang="ts">
import Select from 'openvue/select'

defineProps<{
  label: string
  emptyLabel: string
  options: { label: string, value: string }[]
  disabled?: boolean
}>()
const value = defineModel<string>({ required: true })
const labelId = useId()
</script>

<template>
  <div class="select-field">
    <span
      :id="labelId"
      class="field-label"
    >{{ label }}</span>
    <Select
      v-model="value"
      :aria-labelledby="labelId"
      :placeholder="emptyLabel"
      :options="[{ label: emptyLabel, value: '' }, ...options]"
      option-label="label"
      option-value="value"
      :disabled="disabled"
      filter
      auto-filter-focus
      reset-filter-on-hide
      filter-locale="fr"
      filter-placeholder="Rechercher…"
      empty-filter-message="Aucun résultat."
      filter-message="Résultats de la recherche ({0})"
      selection-message="Option sélectionnée"
      empty-selection-message="Aucune sélection"
      :pt="{ pcFilter: { root: { 'aria-label': 'Rechercher · ' + label } } }"
    >
      <template #value>
        {{ options.find(option => option.value === value)?.label || emptyLabel }}
      </template>
    </Select>
  </div>
</template>
