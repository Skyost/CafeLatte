<script setup lang="ts">
// Enable each link when its public store listing is ready.
const stores = [
  {
    name: 'Google Play',
    icon: 'google-play',
    url: 'https://play.google.com/store/apps/details?id=fr.cafelatte',
    available: false
  },
  {
    name: 'App Store',
    icon: 'app-store',
    url: 'https://apps.apple.com/app/id6839322481',
    available: false
  }
]
</script>

<template>
  <div
    class="mobile-stores"
    role="group"
    aria-label="Télécharger l’application mobile"
  >
    <component
      :is="store.available ? 'a' : 'button'"
      v-for="store in stores"
      :key="store.name"
      v-bind="store.available ? { href: store.url } : { type: 'button', disabled: true }"
      class="store-badge"
    >
      <span
        class="store-icon"
        :class="store.icon"
        aria-hidden="true"
      />
      <span class="store-label">
        <small>{{ store.available ? 'Télécharger' : 'Bientôt disponible' }}</small>
        <strong>{{ store.name }}</strong>
      </span>
    </component>
  </div>
</template>

<style scoped lang="scss">
.mobile-stores {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-3);
  margin-top: var(--space-5);
}

.store-badge {
  display: inline-flex;
  align-items: center;
  gap: var(--space-3);
  min-height: 46px;
  padding: var(--space-2) var(--space-4);
  border: 1px solid var(--control-border);
  border-radius: var(--radius-md);
  background: var(--espresso);
  color: var(--page);
  text-align: left;

  &:disabled {
    background: var(--page);
    color: var(--muted);
    opacity: 1;
  }

  &:any-link:hover {
    background: var(--roast-dark);
  }
}

.store-icon {
  width: 22px;
  height: 22px;
  flex: none;
  background: currentcolor;
  mask: center / contain no-repeat;

  &.google-play {
    mask-image: url('~/assets/stores/google-play.svg');
  }

  &.app-store {
    mask-image: url('~/assets/stores/app-store.svg');
  }
}

.store-label {
  display: grid;
  gap: 2px;
  line-height: 1.1;

  small {
    color: inherit;
    font-size: var(--text-xs);
  }

  strong {
    font-size: var(--text-body);
  }
}
</style>
