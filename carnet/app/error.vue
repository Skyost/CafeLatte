<script setup lang="ts">
import type { NuxtError } from '#app'

const props = defineProps<{ error: NuxtError }>()
const missing = computed(() => props.error.statusCode === 404)
const title = computed(() => missing.value ? 'Page introuvable' : 'Cette page est indisponible')
useHead({
  title: () => title.value + ' · Café Latte',
  htmlAttrs: {
    lang: 'fr'
  }
})
</script>

<template>
  <main class="error-page">
    <LatteBrand />
    <h1>{{ title }}</h1>
    <p>{{ missing ? 'Vérifiez l’adresse ou retrouvez votre agenda.' : 'Le carnet n’a pas pu ouvrir cette page. Réessayez dans un instant.' }}</p>
    <div class="actions">
      <Button
        v-if="!missing"
        as="a"
        href=""
      >
        Recharger la page
      </Button>
      <Button
        as="a"
        variant="outlined"
        href="/carnet"
      >
        Revenir à l’agenda
      </Button>
    </div>
  </main>
</template>

<style scoped lang="scss">
.error-page {
  display: grid;
  align-content: center;
  justify-items: start;
  gap: 1rem;
  max-width: 38rem;
  min-height: 100svh;
  margin-inline: auto;
  padding: 1.5rem;

  .brand {
    margin-block-end: 1rem;
  }

  h1 {
    font-size: clamp(2rem, 5vw, 3.5rem);
    line-height: 1.1;
  }
}
</style>
