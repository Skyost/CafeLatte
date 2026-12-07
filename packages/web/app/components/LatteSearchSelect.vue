<script setup lang="ts">
import Select from 'openvue/select'

defineProps<{
  /** Visible field name, also used to label the combobox and its search box. */
  label: string
  /** Label for the empty-string choice, for example “Toutes les classes”. */
  emptyLabel: string
  /** Selectable nonempty values. The control prepends the empty choice itself. */
  options: { label: string, value: string }[]
  /** Disable opening and changing the selection. */
  disabled?: boolean
}>()
/** Selected option value, or an empty string to clear the filter. */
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
