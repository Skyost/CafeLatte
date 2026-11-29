<script setup lang="ts">
defineProps<{ message: string, failed?: boolean }>()
</script>

<template>
  <div
    v-if="message"
    :class="failed ? 'alert' : 'notice'"
    :role="failed ? 'alert' : 'status'"
  >
    <p>{{ message }}</p>
    <slot />
  </div>
</template>

<style scoped lang="scss">
div {
  display: grid;
  gap: .65rem;
  justify-items: start;
}

p {
  margin: 0;
}
</style>
