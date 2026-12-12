<script setup lang="ts">
import { assignmentDue, lessonBody } from '#shared/journal-blocks'
import { assignmentsOf } from '#shared/assignments'
import { timetableTitle } from '#shared/planner'
import { BookOpen } from '@lucide/vue'
import type { PlannerItem } from '~/composables/useWorkspace'
import { formatDate } from '~/utils/planner'

// The class's last lesson, as a reminder of where the previous one stopped.
const props = defineProps<{ lesson: PlannerItem }>()
const work = computed(() => assignmentsOf(props.lesson.data))
</script>

<template>
  <details
    class="previous"
  >
    <summary>
      <BookOpen :size="16" /> Séance précédente du
      {{ formatDate(lesson.data.start!, { day: 'numeric', month: 'long' }) }}
    </summary>
    <strong>{{ lesson.data.lessonTitle || timetableTitle(lesson.data) }}</strong>
    <p>{{ lessonBody(lesson.data) || 'Aucun contenu renseigné.' }}</p>
    <template v-if="work.length">
      <strong>Travail à faire</strong>
      <ul>
        <li
          v-for="(task, index) in work"
          :key="index"
        >
          {{ task.text }}
          <small v-if="task.due">
            <LatteMetadata :items="{ date: assignmentDue(task.due) }" />
          </small>
        </li>
      </ul>
    </template>
  </details>
</template>

<style scoped lang="scss">
.previous {
  background: var(--panel-tint);
  border: 1px solid var(--line);
  border-radius: var(--radius-md);
  padding: var(--space-3);

  summary {
    cursor: pointer;
    font-weight: var(--weight-semibold);
    color: var(--espresso);
    font-size: var(--text-md);
  }

  summary svg {
    vertical-align: middle;
  }

  strong,
  p {
    display: block;
    font-size: var(--text-md);
    margin-top: var(--space-2);
    white-space: pre-line;
  }
}
</style>
