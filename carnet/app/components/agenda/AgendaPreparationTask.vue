<script setup lang="ts">
import type { ItemData } from '#shared/planner'

defineProps<{
  todo: NonNullable<ItemData['todos']>[number]
  context?: string
  busy: boolean
}>()
const emit = defineEmits<{ change: [event: Event] }>()
</script>

<template>
  <label class="preparation-task">
    <input
      type="checkbox"
      :checked="todo.done"
      :aria-disabled="busy"
      @click="busy && $event.preventDefault()"
      @change="emit('change', $event)"
    >
    <span>
      <span :class="{ struck: todo.done }">{{ todo.text }}</span>
      <small v-if="context">{{ context }}</small>
    </span>
  </label>
</template>

<style scoped lang="scss">
.preparation-task {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr);
  align-items: start;
  gap: .6rem;
  padding: .45rem .4rem;
  border-radius: 6px;
  color: var(--ink);
  font: var(--agenda-copy);
  cursor: pointer;

  &:hover,
  &:focus-within {
    background: var(--panel-tint);
  }

  input {
    // Align the checkbox to the first line, including when a task wraps.
    --check-size: 1.0625rem;

    width: var(--check-size);
    height: var(--check-size);
    margin: 0;
    margin-block-start: max(0px, (1lh - var(--check-size)) / 2);
    font: inherit;
  }

  small {
    display: block;
    margin-block-start: .1rem;
    font: var(--agenda-meta);
  }
}
</style>
