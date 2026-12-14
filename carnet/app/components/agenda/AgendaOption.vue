<script setup lang="ts">
/** Browser preference displayed below the agenda card it controls. */
const checked = defineModel<boolean>({ required: true })
</script>

<template>
  <label class="check-label agenda-option">
    <Checkbox
      v-model="checked"
      binary
    />
    <span><slot /></span>
  </label>
</template>

<style scoped lang="scss">
.agenda-option {
  width: fit-content;
  margin-top: var(--space-2);
  padding-block: var(--space-2);
  color: var(--muted);
  font-size: var(--text-md);
  cursor: pointer;
}
</style>
