<script setup lang="ts">
const { current } = useAsk()
</script>

<template>
  <LatteDialog
    v-if="current"
    :visible="true"
    :title="current.title"
    @update:visible="current.answer(false)"
  >
    <p
      v-if="current.message"
      class="confirm-message"
    >
      {{ current.message }}
    </p>
    <div class="actions confirm-actions">
      <Button
        :autofocus="current.focusCancel"
        type="button"
        variant="outlined"
        @click="current.answer(false)"
      >
        {{ current.cancel || 'Annuler' }}
      </Button>
      <Button
        :autofocus="!current.focusCancel"
        type="button"
        :severity="current.danger ? 'danger' : undefined"
        @click="current.answer(true)"
      >
        {{ current.confirm }}
      </Button>
    </div>
  </LatteDialog>
</template>

<style scoped lang="scss">
.confirm-message {
  margin: 0;
  color: var(--muted);
  line-height: 1.55;
  white-space: pre-line;
  overflow-wrap: anywhere;
}

.confirm-actions {
  justify-content: flex-end;
  margin-top: var(--space-2);
}
</style>
