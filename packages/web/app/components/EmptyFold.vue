<script setup lang="ts">
import type { LucideIcon } from '@lucide/vue'

/** Folded paper corner that illustrates an empty agenda, list or library. */
withDefaults(defineProps<{ icon: LucideIcon, large?: boolean }>(), { large: false })
</script>

<template>
  <span
    class="empty-fold"
    :class="{ large }"
    aria-hidden="true"
  >
    <component
      :is="icon"
      :size="large ? 27 : 24"
      :stroke-width="1.5"
    />
  </span>
</template>

<style scoped lang="scss">
// The surface follows the panel holding the empty state, through `--empty-icon-background`.
.empty-fold {
  display: grid;
  place-items: center;
  flex: none;
  width: 46px;
  height: 46px;
  color: var(--muted);
  background: var(--empty-icon-background, var(--page));
  border: 1px solid var(--latte);
  border-radius: var(--radius-lg) var(--radius-lg) var(--radius-lg) 2px;
  rotate: -4deg;

  &.large {
    width: 58px;
    height: 58px;
  }

  svg {
    rotate: 4deg;
  }
}
</style>
