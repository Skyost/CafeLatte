<script setup lang="ts">
import { CircleAlert, CircleCheck, Info } from '@lucide/vue'

defineProps<{ severity: 'error' | 'info' | 'success' }>()
const icons = { error: CircleAlert, info: Info, success: CircleCheck }
</script>

<template>
  <Message :severity="severity">
    <template #icon>
      <component
        :is="icons[severity]"
        :size="18"
        aria-hidden="true"
      />
    </template>
    <slot />
  </Message>
</template>
