<script setup lang="ts" generic="T extends string | number | undefined">
import Select from 'openvue/select'

const props = defineProps<{
  /** Visible field name, also used to label the combobox and its search box. */
  label: string
  /** Selectable choices, including any empty choice such as “Toutes les classes”. */
  options: { label: string, value: T }[]
  /** Disable opening and changing the selection. */
  disabled?: boolean
  /** Offer a search box above the choices, for long lists. */
  searchable?: boolean
  /** Identifier of a hint that describes the field. */
  describedby?: string
}>()
/** Selected option value. */
const value = defineModel<T>({ required: true })
const labelId = useId()
const selected = computed(() => props.options.find(option => option.value === value.value)?.label)
const search = computed(() => props.searchable
  ? {
      'filter': true,
      'auto-filter-focus': true,
      'reset-filter-on-hide': true,
      'filter-locale': 'fr',
      'filter-placeholder': 'Rechercher…',
      'empty-filter-message': 'Aucun résultat.',
      'filter-message': 'Résultats de la recherche ({0})'
    }
  : {})
</script>

<template>
  <div class="select-field">
    <span
      :id="labelId"
      class="field-label"
    ><slot name="label">{{ label }}</slot></span>
    <Select
      v-model="value"
      v-bind="search"
      :aria-labelledby="labelId"
      :options="options"
      option-label="label"
      option-value="value"
      :disabled="disabled"
      selection-message="Option sélectionnée"
      empty-selection-message="Aucune sélection"
      :pt="{
        label: { 'aria-describedby': describedby },
        pcFilter: { root: { 'aria-label': 'Rechercher · ' + label } },
      }"
    >
      <template #value>
        {{ selected }}
      </template>
    </Select>
  </div>
</template>
