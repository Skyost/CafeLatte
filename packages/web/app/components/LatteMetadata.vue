<script setup lang="ts">
import { Bookmark, CalendarDays, Clock, GraduationCap, Link2, MapPin, School, Users } from '@lucide/vue'

const icons = {
  school: School,
  group: Users,
  location: MapPin,
  date: CalendarDays,
  time: Clock,
  level: GraduationCap,
  chapter: Bookmark,
  link: Link2
}

defineProps<{
  /** Fields in reading order. An absent value takes up no space, including its icon. */
  items: Partial<Record<keyof typeof icons, string | undefined>>
}>()
</script>

<template>
  <span class="latte-metadata">
    <slot />
    <template
      v-for="(value, field) in items"
      :key="field"
    >
      <span
        v-if="value"
        class="detail"
      >
        <component
          :is="icons[field]"
          aria-hidden="true"
        />
        <span>{{ value }}</span>
      </span>
    </template>
  </span>
</template>

<style scoped lang="scss">
.latte-metadata {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-1) var(--space-3);
  min-inline-size: 0;
  overflow-wrap: anywhere;
}

// Wrap between fields first. Keep the icon on the first line of a long room name or URL.
.detail {
  display: inline-flex;
  align-items: flex-start;
  gap: var(--space-1);
  min-inline-size: 0;

  svg {
    flex: none;
    inline-size: 1em;
    block-size: 1em;
    margin-block-start: max(0px, (1lh - 1em) / 2);
  }
}
</style>
