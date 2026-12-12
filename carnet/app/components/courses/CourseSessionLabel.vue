<script setup lang="ts">
import { timetableTitle, type ItemData } from '#shared/planner'
import { formatDate, hour } from '~/utils/planner'

defineProps<{ data: ItemData, otherCourse?: boolean }>()
</script>

<template>
  <span class="session-label">
    <strong>{{ data.lessonTitle || timetableTitle(data) }}</strong>
    <small>
      <LatteMetadata
        :items="{
          date: data.start && formatDate(data.start, { dateStyle: 'medium' }),
          time: data.start && hour(data.start),
          group: data.group,
          link: otherCourse ? 'Autre fiche associée' : undefined,
        }"
      >
        <span v-if="data.lessonTitle && !data.group">{{ data.title }}</span>
      </LatteMetadata>
    </small>
  </span>
</template>

<style scoped lang="scss">
.session-label {
  display: grid;
  min-width: 0;
  gap: var(--space-1);
  overflow-wrap: anywhere;

  small {
    font-weight: var(--weight-regular);
  }
}
</style>
