<script setup lang="ts" generic="T extends string">
import type { LucideIcon } from '@lucide/vue'

defineProps<{
  label: string
  modelValue: string
  options: { value: T, label: string, icon: LucideIcon }[]
}>()
defineEmits<{ 'update:modelValue': [value: T] }>()
</script>

<template>
  <SelectButton
    :model-value="modelValue"
    :options="options"
    option-label="label"
    option-value="value"
    :allow-empty="false"
    :aria-label="label"
    class="icon-choices"
    @update:model-value="$emit('update:modelValue', $event)"
  >
    <template #option="{ option }">
      <span class="choice-label"><component
        :is="option.icon"
        :size="17"
        aria-hidden="true"
      />{{ option.label }}</span>
    </template>
  </SelectButton>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.icon-choices {
  max-width: 100%;
  flex-wrap: wrap;
}

.choice-label {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: var(--space-2);
  vertical-align: middle;

  svg {
    flex-shrink: 0;
  }
}

@media (width <= #{$xs}) {
  .icon-choices {
    width: 100%;
    flex-wrap: nowrap;

    :deep(button) {
      flex: 1;
      min-width: 0;
      padding-inline: var(--space-1);
    }
  }

  .choice-label {
    flex-direction: column;
    gap: var(--space-1);
  }
}
</style>
