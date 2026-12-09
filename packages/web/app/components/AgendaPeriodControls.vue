<script setup lang="ts">
import { ChevronLeft, ChevronRight } from '@lucide/vue'

defineProps<{ first?: boolean, last?: boolean }>()
/**
 * Emit a relative step of -1 or +1, or request a return to today. The parent owns the selected day
 * or week.
 */
defineEmits<{ step: [direction: number], today: [] }>()
</script>

<template>
  <div class="agenda-controls">
    <div class="arrows">
      <Button
        type="button"
        variant="text"
        aria-label="Période précédente"
        :disabled="first"
        @click="$emit('step', -1)"
      >
        <template #icon>
          <ChevronLeft :size="18" />
        </template>
      </Button>
      <Button
        type="button"
        variant="text"
        aria-label="Période suivante"
        :disabled="last"
        @click="$emit('step', 1)"
      >
        <template #icon>
          <ChevronRight :size="18" />
        </template>
      </Button>
    </div>
    <Button
      type="button"
      variant="outlined"
      class="quiet today-button"
      @click="$emit('today')"
    >
      Aujourd’hui
    </Button>
    <slot />
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.agenda-controls {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  margin-bottom: var(--space-4);
}

.arrows {
  border: 1px solid var(--control-border);
  border-radius: var(--radius-md);
  display: flex;

  .icon-button {
    height: 36px;
    width: 32px;
  }
}

.agenda-controls .today-button {
  min-height: 38px;
  padding: var(--space-2) var(--space-5);
}

@media (width <= #{$sm}) {
  .agenda-controls {
    gap: var(--space-1);
  }

  .agenda-controls .today-button {
    font-size: var(--text-sm);
    padding-inline: var(--space-2);
  }
}
</style>
