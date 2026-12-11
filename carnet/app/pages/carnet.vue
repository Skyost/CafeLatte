<script setup lang="ts">
definePageMeta({
  path: '/carnet/:rubrique(seances|cours|notes|ecran|liens|pronote|compte)?',
  middleware: (to) => {
    if (to.params.rubrique === 'cours') {
      return navigateTo({ path: '/carnet/seances', query: to.query, hash: to.hash }, { replace: true })
    }
  },
  key: 'carnet'
})
</script>

<template>
  <PlannerWorkspace />
</template>
