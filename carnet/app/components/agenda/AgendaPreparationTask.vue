<script setup lang="ts">
import type { ItemData } from '#shared/planner'

defineProps<{
  todo: NonNullable<ItemData['todos']>[number]
  context?: string
  busy: boolean
  save: (done: boolean, input: HTMLInputElement) => Promise<void>
}>()
</script>

<template>
  <label class="preparation-task">
    <TaskCheckbox
      :done="todo.done"
      :busy="busy"
      :save="save"
    />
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
  gap: var(--space-2);
  padding: var(--space-2);
  border-radius: var(--radius-sm);
  color: var(--ink);
  font: var(--agenda-copy);
  cursor: pointer;

  &:hover,
  &:focus-within {
    background: var(--panel-tint);
  }

  .latte-checkbox {
    // Align the checkbox to the first line, including when a task wraps.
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
