<script setup lang="ts">
import { Trash2 } from '@lucide/vue'
</script>

<template>
  <Button
    type="button"
    severity="danger"
    variant="text"
    aria-label="Supprimer"
    title="Supprimer"
  >
    <template #icon>
      <Trash2 :size="18" />
    </template>
  </Button>
</template>
