<script setup lang="ts">
import { hiddenInAgenda } from '#shared/lesson-visibility'
import { timetableNotice, timetableTitle } from '#shared/planner'
import { assignmentDue, hasLessonContent, lessonBody } from '#shared/journal-blocks'
import { assignmentsOf } from '#shared/assignments'
import type { ItemData, PlannerItem } from '~/composables/useWorkspace'
import { schoolName } from '~/utils/planner'

const props = defineProps<{ day: Date, items: PlannerItem[], showSchool: boolean }>()
const emit = defineEmits<{ edit: [PlannerItem], prepare: [PlannerItem] }>()
function contentTypes(data: ItemData) {
  if (data.kind !== 'lesson') {
    return ''
  }
  const names = [...new Set(data.lessonCategories?.map(block => block.name))]
  const planned = [data.plannedCategory || data.categoryDrafts?.single, ...(data.additionalContents || []).map(b => b.plannedCategory)].filter(Boolean)
  return names.join(', ') || (planned.length ? 'Prévu : ' + [...new Set(planned)].join(', ') : '')
}

const entries = computed(() => props.items.map((item) => {
  const data = item.data
  return {
    ...data,
    title: timetableTitle(data),
    hidden: hiddenInAgenda(item),
    id: item.id,
    start: data.start!,
    school: props.showSchool && data.schoolPortal ? schoolName(data.schoolPortal) : undefined,
    category: contentTypes(data),
    notice: timetableNotice(data),
    cancelled: data.sourceStatus === 'cancelled',
    summary: data.kind === 'lesson' ? lessonBody(data) : undefined,
    filled: hasLessonContent(data),
    work: data.kind === 'lesson' && data.homework ? assignmentsOf(data).map(task => ({ ...task, due: assignmentDue(task.due) })) : undefined,
    item
  }
}))
</script>

<template>
  <AgendaDayTimeline
    :day="day"
    :entries="entries"
    :open="entry => emit('edit', entry.item)"
    :prepare="entry => emit('prepare', entry.item)"
  />
</template>
