<script setup lang="ts">
import { CalendarDays } from '@lucide/vue'
import type { PlannerItem } from '#shared/planner'
import { errorText, formatDate } from '~/utils/planner'
import { fold } from '~/utils/search'

const props = defineProps<{ courseId: string }>()
const { items, linkCourse, acknowledgeError } = useWorkspace()
const query = ref(''), limit = ref(20), busy = ref(false), error = ref('')
// Redraws the boxes after a failed change, since the stored links did not move.
const failures = ref(0)
const scheduled = computed(() => items.value.filter(row => row.data.kind === 'lesson' && row.data.start))
const count = computed(() => scheduled.value.filter(row => row.data.courseId === props.courseId).length)
const choices = computed(() => {
  const match = fold(query.value)
  return scheduled.value.filter(({ data }) => fold([data.lessonTitle, data.title, data.group, data.start?.slice(0, 10)].join(' ')).includes(match))
    .sort((a, b) => Number(b.data.courseId === props.courseId) - Number(a.data.courseId === props.courseId)
      || Date.parse(b.data.start!) - Date.parse(a.data.start!))
})
watch(query, () => {
  limit.value = 20
})
async function toggle(row: PlannerItem, checked: boolean) {
  busy.value = true
  error.value = ''
  try {
    await linkCourse(row, checked ? props.courseId : undefined)
  }
  catch (issue) {
    failures.value++
    acknowledgeError(issue)
    error.value = errorText(issue)
  }
  finally { busy.value = false }
}
</script>

<template>
  <details class="session-links">
    <summary><CalendarDays :size="17" />Séances de l’agenda <small>{{ count }}</small></summary>
    <div class="session-choices">
      <p>Cochez les séances qui utilisent cette fiche. Leur contenu reste modifiable dans l’agenda.</p>
      <label>Rechercher une séance<InputText
        v-model="query"
        type="search"
        placeholder="Matière, classe ou date"
      /></label>
      <LatteMessage
        v-if="error"
        severity="error"
      >
        {{ error }}
      </LatteMessage>
      <p v-if="!choices.length">
        Aucune séance correspondante.
      </p>
      <label
        v-for="row in choices.slice(0, limit)"
        :key="row.id"
        class="session-choice"
      >
        <Checkbox
          :key="failures"
          binary
          :model-value="row.data.courseId === courseId"
          :disabled="busy || (!!row.data.courseId && row.data.courseId !== courseId)"
          @update:model-value="toggle(row, $event)"
        />
        <span>{{ row.data.lessonTitle || row.data.title }}
          <small>{{ [formatDate(row.data.start!, { dateStyle: 'medium', timeStyle: 'short' }), row.data.group, row.data.courseId && row.data.courseId !== courseId ? 'Autre fiche associée' : ''].filter(Boolean).join(' · ') }}</small>
        </span>
      </label>
      <Button
        v-if="choices.length > limit"
        type="button"
        variant="outlined"
        @click="limit += 20"
      >
        Afficher la suite
      </Button>
    </div>
  </details>
</template>

<style scoped lang="scss">
.session-links {
  background: var(--foam);
  border: 1px solid var(--line);
  border-radius: var(--radius-lg);

  summary {
    cursor: pointer;
    padding: var(--space-3) var(--space-4);
    font-weight: var(--weight-semibold);

    svg {
      vertical-align: middle;
      margin-inline: var(--space-2);
    }

    small {
      margin-inline-start: var(--space-2);
      color: var(--muted);
    }
  }
}

.session-choices {
  display: grid;
  padding: 0 var(--space-4) var(--space-4);
  gap: var(--space-2);
  max-height: 23rem;
  overflow-y: auto;

  p {
    margin: 0;
  }
}

.session-choice {
  display: flex;
  align-items: center;
  gap: var(--space-3);

  small {
    display: block;
    font-weight: var(--weight-regular);
    color: var(--muted);
  }
}
</style>
