<script setup lang="ts">
import { BookOpen, CalendarDays, Link2, Monitor, School, StickyNote } from '@lucide/vue'
import { NuxtLink } from '#components'
import { sectionNames, sectionPaths, type Section } from '@cafe-latte/web/notebook'

/** A static selection illustrates the sidebar without introducing links into the demo. */
defineProps<{ illustration?: Section }>()
const emit = defineEmits<{ navigate: [] }>()
const links = [
  { id: 'agenda', icon: CalendarDays },
  { id: 'courses', icon: BookOpen },
  { id: 'notes', icon: StickyNote },
  { id: 'board', icon: Monitor },
  { id: 'links', icon: Link2 },
  { id: 'pronote', icon: School }
] as const
function linkProps(section: Section) {
  return {
    to: sectionPaths[section],
    exactActiveClass: 'active',
    onClick: () => emit('navigate')
  }
}
</script>

<template>
  <component
    :is="illustration ? 'div' : 'nav'"
    class="notebook-navigation"
    :aria-label="illustration ? undefined : 'Carnet'"
  >
    <component
      :is="illustration ? 'span' : NuxtLink"
      v-for="link in links"
      :key="link.id"
      class="section-link"
      :class="{ active: illustration === link.id }"
      v-bind="illustration ? {} : linkProps(link.id)"
    >
      <component
        :is="link.icon"
        :size="19"
        :stroke-width="1.7"
      />{{ sectionNames[link.id] }}
    </component>
  </component>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.notebook-navigation {
  display: grid;
  gap: var(--space-1);
}

.section-link {
  min-height: 43px;
  padding: var(--space-3);
  display: flex;
  align-items: center;
  gap: var(--space-3);
  border-radius: var(--radius-md);
  text-align: left;
  color: var(--on-chrome, var(--foam));
  font-size: var(--text-control);
  font-weight: var(--weight-medium);

  &.active,
  &:any-link:hover {
    background: color-mix(in srgb, var(--on-chrome, var(--foam)) 11%, transparent);
    color: var(--on-chrome-strong, var(--page));
  }

  &.active {
    box-shadow: inset 3px 0 var(--accent-light);
  }

  &:last-child {
    margin-top: var(--space-4);
  }
}

@media (prefers-reduced-motion: no-preference) {
  .section-link:any-link {
    transition: background-color 0.16s, border-color 0.16s;
  }
}

@media (width <= #{$lg}) {
  .section-link {
    padding-inline: var(--space-2);
    gap: var(--space-2);
  }
}

@media (width <= #{$compact}) {
  .section-link:last-child {
    margin-top: 2px;
  }
}
</style>
