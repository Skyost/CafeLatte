<script setup lang="ts">
import type { LucideIcon } from '@lucide/vue'

defineProps<{ icon: LucideIcon, title: string }>()
</script>

<template>
  <div class="sheet-empty">
    <EmptyFold :icon="icon" />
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
</style>
