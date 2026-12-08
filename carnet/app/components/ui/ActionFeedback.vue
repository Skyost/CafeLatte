<script setup lang="ts">
defineProps<{ message: string, failed?: boolean, success?: boolean, progress?: string }>()
</script>

<template>
  <p
    v-if="progress"
    role="status"
  >
    {{ progress }}
  </p>
  <LatteMessage
    v-else-if="message"
    :severity="failed ? 'error' : success ? 'success' : 'info'"
  >
    <span>{{ message }}</span>
    <slot />
  </LatteMessage>
</template>
