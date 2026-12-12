<script setup lang="ts">
import { CircleUserRound, HardDrive, LogOut, Menu, Search, X } from '@lucide/vue'
import { sectionPaths } from '~/utils/planner'

const menu = defineModel<boolean>('menu', { required: true })
const emit = defineEmits<{ leave: [], search: [] }>()
const { mode, email } = useWorkspace()
const availability = useOfflineNotebook(mode)
const shortcut = import.meta.client && /Mac|iPhone|iPad/.test(navigator.platform) ? '⌘ K' : 'Ctrl K'
function search() {
  menu.value = false
  emit('search')
}
</script>

<template>
  <aside
    class="sidebar"
    aria-label="Navigation du carnet"
    :class="{ expanded: menu }"
  >
    <div class="side-top">
      <LatteBrand inverse />
      <button
        class="side-icon mobile-only"
        aria-label="Rechercher dans le carnet"
        @click="search"
      >
        <Search :size="20" />
      </button>
      <button
        class="side-icon mobile-only"
        aria-controls="carnet-navigation"
        :aria-expanded="menu"
        aria-label="Navigation"
        @click="menu = !menu"
      >
        <X v-if="menu" /><Menu v-else />
      </button>
    </div>
    <div
      id="carnet-navigation"
      class="side-inner"
    >
      <button
        class="side-search"
        @click="search"
      >
        <Search
          :size="17"
          :stroke-width="1.8"
        /><span>Rechercher</span><kbd>{{ shortcut }}</kbd>
      </button>
      <NotebookNavigation @navigate="menu = false" />
      <div class="account-panel">
        <span class="profile-icon"><CircleUserRound
          v-if="mode === 'account'"
          :size="20"
        /><HardDrive
          v-else
          :size="18"
        /></span><NuxtLink
          class="account-name"
          :to="sectionPaths.account"
          @click="menu = false"
        ><b>{{ mode === 'account' ? 'Mon compte' : 'Carnet local' }}</b><small
          :class="{ availability: mode === 'local' }"
          :title="email"
        >{{ mode === 'account' ? email : availability }}</small></NuxtLink><button
          class="side-icon"
          :aria-label="mode === 'account' ? 'Se déconnecter' : 'Fermer le carnet local'"
          :title="mode === 'account' ? 'Se déconnecter' : 'Fermer le carnet local'"
          @click="emit('leave')"
        >
          <LogOut :size="18" />
        </button>
      </div>
    </div>
  </aside>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.sidebar {
  position: sticky;
  top: 0;
  align-self: start;
  min-height: 100svh;
  height: 100svh;
  display: flex;
  flex-direction: column;
  color: var(--on-chrome);
  background-color: var(--chrome);
  background-image: linear-gradient(110deg, color-mix(in srgb, var(--on-chrome-strong) 1%, transparent), transparent);
  padding: var(--space-8) var(--space-4) var(--space-4);
}

.side-top {
  display: flex;
  align-items: center;
  gap: var(--space-1);
  padding: var(--space-1) var(--space-2) var(--space-8);

  :deep(.brand) {
    margin-inline-end: auto;
  }
}

.side-inner {
  display: flex;
  flex-direction: column;
  flex: 1;
  min-height: 0;

}

.side-search {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  min-height: 40px;
  margin-bottom: var(--space-5);
  padding: var(--space-2) var(--space-3);
  border: 1px solid color-mix(in srgb, var(--on-chrome-muted) 22%, transparent);
  border-radius: var(--radius-md);
  background: color-mix(in srgb, var(--on-chrome) 6%, transparent);
  color: var(--on-chrome-muted);
  font-size: var(--text-md);
  text-align: left;

  span {
    flex: 1;
  }

  kbd {
    font: inherit;
    font-size: var(--text-xs);
    padding: 1px var(--space-2);
    border-radius: var(--radius-xs);
    border: 1px solid color-mix(in srgb, var(--on-chrome-muted) 30%, transparent);
  }

  &:hover {
    background: color-mix(in srgb, var(--on-chrome) 11%, transparent);
    color: var(--on-chrome-strong);
  }
}

.account-panel {
  margin-top: auto;
  padding: var(--space-5) var(--space-1) 0;
  display: flex;
  align-items: center;
  gap: var(--space-2);
  border-top: 1px solid color-mix(in srgb, var(--on-chrome-muted) 18%, transparent);

  .account-name {
    flex: 1;
    min-width: 0;
    display: grid;
    gap: 2px;
    padding: var(--space-2) var(--space-1);
    border-radius: var(--radius-sm);
    color: var(--on-chrome);
    text-align: left;
  }

  b {
    font-size: var(--text-md);
  }

  small {
    color: var(--on-chrome-muted);
    font-size: var(--text-xs);
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }

  .availability {
    white-space: normal;
    overflow-wrap: anywhere;
  }

  .account-name:hover {
    background: color-mix(in srgb, var(--on-chrome) 11%, transparent);
  }
}

.profile-icon {
  height: 34px;
  width: 34px;
  display: grid;
  place-items: center;
  border-radius: 50%;
  background: color-mix(in srgb, var(--on-chrome) 13%, transparent);
  color: var(--on-chrome);
  flex: none;
}

.side-icon {
  color: var(--on-chrome);
  display: grid;
  place-items: center;
  padding: var(--space-2);
  border-radius: var(--radius-sm);

  &:hover {
    background: color-mix(in srgb, var(--on-chrome) 11%, transparent);
  }
}

.mobile-only {
  display: none;
}

@media (width <= #{$xl}) {
  .sidebar {
    padding-inline: var(--space-3);
  }
}

@media (width <= #{$lg}) {
  .sidebar {
    --brand-width: 141px;
  }

  .side-top {
    padding-inline: var(--space-1);
  }

  .side-search kbd {
    display: none;
  }
}

@media (width <= #{$compact}) {
  .sidebar {
    --brand-width: 145px;

    height: auto;
    min-height: 0;
    position: relative;
    z-index: 3;
    padding: var(--space-3) var(--space-5);
    display: block;
  }

  .side-top {
    padding: 0;
  }

  .mobile-only {
    display: grid;
  }

  .side-search {
    display: none;
  }

  .side-inner {
    display: none;
  }

  .sidebar.expanded .side-inner {
    display: flex;
    padding-top: var(--space-3);
  }

  .account-panel {
    margin-top: var(--space-3);
    padding-block: var(--space-3) 2px;
  }
}
</style>
