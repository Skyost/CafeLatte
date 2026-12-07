<script setup lang="ts">
defineProps<{ message: string, failed?: boolean }>()
</script>

<template>
  <Message
    v-if="message"
    :severity="failed ? 'error' : 'info'"
  >
    <p>{{ message }}</p>
    <slot />
  </Message>
</template>
