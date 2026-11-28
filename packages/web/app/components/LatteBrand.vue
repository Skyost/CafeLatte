<script setup lang="ts">
// `inverse` is for roasted surfaces, which stay dark in both themes. Elsewhere the logo follows the theme.
defineProps<{ inverse?: boolean }>()

// Both apps serve the original shared artwork at the same public URLs.
const signature = '/brand/logo.svg'
const inverseSignature = '/brand/logo-reversed.svg'
</script>

<template>
  <img
    v-if="inverse"
    class="brand"
    :src="inverseSignature"
    width="586"
    height="144"
    alt="Café Latte"
  >
  <span
    v-else
    class="brand themed"
  >
    <img
      class="latte-brand-light"
      :src="signature"
      width="586"
      height="144"
      alt="Café Latte"
    ><img
      class="latte-brand-dark"
      :src="inverseSignature"
      width="586"
      height="144"
      alt=""
    >
  </span>
</template>

<style scoped lang="scss">
.brand {
  display: block;
  width: var(--brand-width, 166px);
  max-width: 100%;
  height: auto;
}

.themed img {
  display: block;
  width: 100%;
  height: auto;
}
</style>

<style lang="scss">
// Global so that the theme set on the root element reaches the scoped logo.
.latte-brand-dark {
  display: none !important;
}

@mixin dark-logo {
  .latte-brand-light {
    display: none !important;
  }

  .latte-brand-dark {
    display: block !important;
  }
}

@media (prefers-color-scheme: dark) {
  :root:not([data-theme='light']) {
    @include dark-logo;
  }
}

:root[data-theme='dark'] {
  @include dark-logo;
}
</style>
