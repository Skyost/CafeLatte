<script setup lang="ts">
const { current } = useAsk()
const confirmButton = ref<HTMLButtonElement>()
watch(confirmButton, button => button?.focus())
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
    <div class="confirm-actions">
      <button
        type="button"
        class="button"
        @click="current.answer(false)"
      >
        {{ current.cancel || 'Annuler' }}
      </button>
      <button
        ref="confirmButton"
        type="button"
        class="button"
        :class="current.danger ? 'danger' : 'primary'"
        @click="current.answer(true)"
      >
        {{ current.confirm }}
      </button>
    </div>
  </LatteDialog>
</template>

<style scoped lang="scss">
.confirm-message {
  margin: 0;
  color: var(--muted);
  line-height: 1.55;
}

.confirm-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: flex-end;
  gap: 10px;
  margin-top: .5rem;
}
</style>
