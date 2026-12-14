<template>
  <div class="account-action-row">
    <div class="account-details">
      <slot />
    </div>
    <div
      v-if="$slots.actions"
      class="actions"
    >
      <slot name="actions" />
    </div>
  </div>
</template>

<style scoped lang="scss">
.account-action-row {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  align-items: center;
  gap: var(--space-3) var(--space-6);
  width: 100%;

  @container (width >= 50rem) {
    &:has(> .actions) {
      grid-template-columns: minmax(0, 1fr) auto;
    }
  }
}

.account-details {
  display: grid;
  gap: var(--space-2);
  min-width: 0;
  overflow-wrap: anywhere;
}

.actions {
  justify-content: flex-end;

  :deep(svg) {
    flex: none;
  }

  @container (width < 50rem) {
    display: grid;
    grid-template-columns: minmax(0, 1fr);
    gap: var(--space-2);
  }
}
</style>
