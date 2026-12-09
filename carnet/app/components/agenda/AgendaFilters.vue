<script setup lang="ts">
import { SlidersHorizontal } from '@lucide/vue'
import LatteDialog from '~/components/ui/LatteDialog.vue'
import { schoolName } from '~/utils/planner'

defineProps<{ schools: string[], groups: string[], hasClasses: boolean }>()
const school = defineModel<string>('school', { required: true })
const group = defineModel<string>('group', { required: true })
const open = ref(false)
const summary = computed(() => [school.value && schoolName(school.value), group.value].filter(Boolean).join(' · '))
const trigger = useTemplateRef('trigger')
const fields = useTemplateRef('fields')

async function close() {
  open.value = false
  await nextTick()
  const target = trigger.value?.getClientRects().length ? trigger.value : fields.value?.querySelector<HTMLElement>('select, [role="combobox"]')
  target?.focus()
}
</script>

<template>
  <div class="agenda-filters">
    <button
      ref="trigger"
      type="button"
      class="button filter-trigger"
      :class="{ paired: schools.length > 1 && hasClasses }"
      aria-haspopup="dialog"
      :aria-expanded="open"
      @click="open = true"
    >
      <SlidersHorizontal :size="17" />Filtres
      <span
        v-if="summary"
        class="filter-summary"
      >{{ summary }}</span>
    </button>
    <component
      :is="open ? LatteDialog : 'div'"
      v-bind="open ? { visible: true, title: 'Filtres de l’agenda' } : { class: 'inline-filters' }"
      @update:visible="close"
    >
      <div
        ref="fields"
        class="filter-fields"
        :class="{ paired: schools.length > 1 && hasClasses, dialog: open }"
      >
        <LatteSelect
          v-if="schools.length > 1"
          v-model="school"
          label="Établissement"
          :options="[{ label: 'Tous les établissements', value: '' }, ...schools.map(portal => ({ label: schoolName(portal), value: portal }))]"
        />
        <LatteSelect
          v-if="hasClasses"
          v-model="group"
          label="Classe"
          searchable
          :options="[{ label: groups.length ? 'Toutes les classes' : 'Aucune classe', value: '' }, ...groups.map(name => ({ label: name, value: name }))]"
          :disabled="!groups.length"
        />
      </div>
      <div
        v-if="open"
        class="filter-actions"
      >
        <Button
          v-if="summary"
          type="button"
          variant="link"
          @click="school = ''; group = ''"
        >
          Réinitialiser
        </Button>
        <Button
          type="button"
          @click="close"
        >
          Voir l’agenda
        </Button>
      </div>
    </component>
  </div>
</template>

<style scoped lang="scss">
.agenda-filters {
  container-type: inline-size;
  margin-block: 0 var(--space-4);
}

.filter-fields {
  display: grid;
  gap: var(--space-3) var(--space-4);
  grid-template-columns: minmax(0, 23rem);

  &.paired {
    grid-template-columns: minmax(0, 1.4fr) minmax(0, 1fr);
  }

  &.dialog {
    grid-template-columns: minmax(0, 1fr);
  }
}

.filter-trigger {
  display: none;
  max-width: 100%;

  .filter-summary {
    border-inline-start: 1px solid var(--line);
    padding-inline-start: var(--space-2);
    font-size: var(--text-md);
    font-weight: var(--weight-medium);
    overflow: hidden;
    white-space: nowrap;
    text-overflow: ellipsis;
  }
}

.filter-actions {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-3);
  align-items: center;
  margin-top: var(--space-5);

  .primary {
    margin-inline-start: auto;
  }
}

@container (max-width: 29rem) {
  .filter-trigger.paired {
    display: inline-flex;
  }

  .inline-filters .filter-fields.paired {
    display: none;
  }
}
</style>
