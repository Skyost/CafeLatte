<script setup lang="ts">
definePageMeta({
  path: '/carnet/:rubrique(notes|ecran|liens|pronote|compte)?',
  key: 'carnet'
})
</script>

<template>
  <PlannerWorkspace />
</template>
