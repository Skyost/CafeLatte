<script setup lang="ts">
import { Link2, RotateCw } from '@lucide/vue'
// `connect` links a school for the first time; otherwise the existing connection is renewed.
defineProps<{ portal: string, connect?: boolean }>()
</script>

<template>
  <NuxtLink
    class="button reconnect"
    :to="{
      path: '/carnet/pronote',
      query: {
        etablissement: portal,
      },
    }"
    target="_blank"
    rel="noopener"
  >
    <component
      :is="connect ? Link2 : RotateCw"
      :size="15"
      aria-hidden="true"
    />{{
      connect ? 'Relier le compte professeur' : 'Renouveler la connexion'
    }}
  </NuxtLink>
</template>
