<script setup lang="ts">
import { sectionNames, type Section } from '@cafe-latte/web/notebook'

defineProps<{ section: Section, today: Date, headingTag?: 'h1' | 'h2' }>()
const dateFormat = new Intl.DateTimeFormat('fr-FR', { dateStyle: 'full' })
</script>

<template>
  <div class="page-heading">
    <div class="today-line">
      <span>{{ dateFormat.format(today) }}</span>
    </div>
    <component
      :is="headingTag || 'h1'"
      class="section-heading"
    >
      {{ sectionNames[section] }}
    </component>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.page-heading {
  min-width: 0;
}

.page-heading .section-heading {
  font-family: var(--serif);
  font-weight: var(--weight-regular);
  font-size: var(--section-title-size, clamp(2.7rem, 4.2vw, 4.3rem));
  line-height: 1.08;
  letter-spacing: -0.055em;
}

.today-line {
  color: var(--muted);
  font-size: var(--text-md);
  margin-bottom: var(--space-2);
  display: flex;
  align-items: center;
  gap: var(--space-2);

  span::first-letter {
    text-transform: uppercase;
  }

  &::before {
    content: '';
    width: 7px;
    height: 7px;
    border-radius: 50%;
    background: var(--caramel);
  }
}

@media (width <= #{$compact}) {
  .today-line {
    font-size: var(--text-xs);
    gap: var(--space-1);
  }
}
</style>
