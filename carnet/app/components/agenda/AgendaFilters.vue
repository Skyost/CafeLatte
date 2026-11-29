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
  const target = trigger.value?.getClientRects().length ? trigger.value : fields.value?.querySelector('select')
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
        <label v-if="schools.length > 1">Établissement
          <select
            v-model="school"
            aria-label="Établissement"
          >
            <option value="">Tous les établissements</option>
            <option
              v-for="portal in schools"
              :key="portal"
              :value="portal"
            >{{ schoolName(portal) }}</option>
          </select>
        </label>
        <label v-if="hasClasses">Classe
          <select
            v-model="group"
            aria-label="Classe"
            :disabled="!groups.length"
          >
            <option value="">{{ groups.length ? 'Toutes les classes' : 'Aucune classe' }}</option>
            <option
              v-for="name in groups"
              :key="name"
              :value="name"
            >{{ name }}</option>
          </select>
        </label>
      </div>
      <div
        v-if="open"
        class="filter-actions"
      >
        <button
          v-if="summary"
          type="button"
          class="text-button"
          @click="school = ''; group = ''"
        >
          Réinitialiser
        </button>
        <button
          type="button"
          class="button primary"
          @click="close"
        >
          Voir l’agenda
        </button>
      </div>
    </component>
  </div>
</template>

<style scoped lang="scss">
.agenda-filters {
  container-type: inline-size;
  margin-block: 0 1.1rem;
}

.filter-fields {
  display: grid;
  gap: .75rem 1rem;
  grid-template-columns: minmax(0, 23rem);

  &.paired {
    grid-template-columns: minmax(0, 1.4fr) minmax(0, 1fr);
  }

  &.dialog {
    grid-template-columns: minmax(0, 1fr);
  }

  label {
    min-width: 0;
  }

  select {
    text-overflow: ellipsis;
  }
}

.filter-trigger {
  display: none;
  max-width: 100%;

  .filter-summary {
    border-inline-start: 1px solid var(--line);
    padding-inline-start: .55rem;
    font-size: .86rem;
    font-weight: 500;
    overflow: hidden;
    white-space: nowrap;
    text-overflow: ellipsis;
  }
}

.filter-actions {
  display: flex;
  flex-wrap: wrap;
  gap: .75rem;
  align-items: center;
  margin-top: 1.35rem;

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
