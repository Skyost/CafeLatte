<script setup lang="ts">
import { assignmentDue, lessonBody } from '#shared/journal-blocks'
import { assignmentsOf } from '#shared/assignments'
import { timetableTitle } from '#shared/planner'
import { History } from '@lucide/vue'
import type { PlannerItem } from '~/composables/useWorkspace'
import { formatDate } from '~/utils/planner'

// The class's last lesson, as a reminder of where the previous one stopped.
const props = defineProps<{ lesson: PlannerItem }>()
const work = computed(() => assignmentsOf(props.lesson.data))
</script>

<template>
  <EntrySection
    :title="'Séance précédente du ' + formatDate(lesson.data.start!, { day: 'numeric', month: 'long' })"
    :icon="History"
    preference="previous"
  >
    <div class="previous">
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
    </div>
  </EntrySection>
</template>

<style scoped lang="scss">
.previous {
  background: var(--panel-tint);
  border: 1px solid var(--line);
  border-radius: var(--radius-md);
  padding: var(--space-3);

  strong,
  p {
    display: block;
    font-size: var(--text-md);
    white-space: pre-line;

    &:not(:first-child) {
      margin-top: var(--space-2);
    }
  }
}
</style>
