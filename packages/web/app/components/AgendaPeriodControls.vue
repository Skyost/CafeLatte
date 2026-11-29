<script setup lang="ts">
import { ChevronLeft, ChevronRight } from '@lucide/vue'

defineProps<{ first?: boolean, last?: boolean }>()
defineEmits<{ step: [direction: number], today: [] }>()
</script>

<template>
  <div class="agenda-controls">
    <div class="arrows">
      <button
        type="button"
        class="icon-button"
        aria-label="Période précédente"
        :disabled="first"
        @click="$emit('step', -1)"
      >
        <ChevronLeft :size="18" />
      </button>
      <button
        type="button"
        class="icon-button"
        aria-label="Période suivante"
        :disabled="last"
        @click="$emit('step', 1)"
      >
        <ChevronRight :size="18" />
      </button>
    </div>
    <button
      type="button"
      class="button quiet today-button"
      @click="$emit('today')"
    >
      Aujourd’hui
    </button>
    <slot />
  </div>
</template>

<style scoped lang="scss">
.agenda-controls {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 16px;
}

.arrows {
  border: 1px solid var(--control-border);
  border-radius: 8px;
  display: flex;

  .icon-button {
    height: 36px;
    width: 32px;
  }
}

.agenda-controls .today-button {
  min-height: 38px;
  padding: 7px 18px;
}

@media (width <= 465px) {
  .agenda-controls {
    gap: 5px;
  }

  .agenda-controls .today-button {
    font-size: 0.83rem;
    padding-inline: 8px;
  }
}
</style>
