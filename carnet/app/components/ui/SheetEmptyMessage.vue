<script setup lang="ts">
import type { LucideIcon } from '@lucide/vue'

defineProps<{ icon: LucideIcon, title: string }>()
</script>

<template>
  <div class="sheet-empty">
    <span
      class="empty-fold"
      aria-hidden="true"
    >
      <component
        :is="icon"
        :size="24"
        :stroke-width="1.5"
      />
    </span>
    <div class="empty-copy">
      <p><strong>{{ title }}</strong> <slot /></p>
      <slot name="action" />
    </div>
  </div>
</template>

<style scoped lang="scss">
.sheet-empty {
  display: flex;
  align-items: center;
  gap: var(--space-4);
  padding-block: var(--space-2) var(--space-1);

  p {
    margin: 0;
    color: var(--muted);
    font-size: var(--text-md);
    line-height: 1.5;
  }

  strong {
    color: var(--espresso);
    font-weight: var(--weight-semibold);
  }
}

.empty-copy {
  display: grid;
  justify-items: start;
  gap: var(--space-2);
}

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

  svg {
    rotate: 4deg;
  }
}
</style>
