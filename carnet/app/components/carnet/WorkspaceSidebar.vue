<script setup lang="ts">
import { CircleUserRound, HardDrive, LogOut, Menu, Search, X } from '@lucide/vue'
import { sectionPaths } from '~/utils/planner'

const menu = defineModel<boolean>('menu', { required: true })
const emit = defineEmits<{ leave: [], search: [] }>()
const { mode, email } = useWorkspace()
const shortcut = import.meta.client && /Mac|iPhone|iPad/.test(navigator.platform) ? '⌘ K' : 'Ctrl K'
function search() {
  menu.value = false
  emit('search')
}
</script>

<template>
  <aside
    class="sidebar"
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
        ><b>{{ mode === 'account' ? 'Mon compte' : 'Carnet local' }}</b><small :title="email">{{ mode === 'account' ? email : 'Sur cet appareil' }}</small></NuxtLink><button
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
  padding: 32px 17px 17px;
}

.side-top {
  display: flex;
  align-items: center;
  gap: 4px;
  padding: 3px 7px 30px;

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
  gap: 10px;
  min-height: 40px;
  margin-bottom: 18px;
  padding: 8px 10px 8px 12px;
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
    padding: 1px 6px;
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
  padding: 18px 4px 0;
  display: flex;
  align-items: center;
  gap: 10px;
  border-top: 1px solid color-mix(in srgb, var(--on-chrome-muted) 18%, transparent);

  .account-name {
    flex: 1;
    min-width: 0;
    display: grid;
    gap: 3px;
    padding: 7px;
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
  padding: 7px;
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
    padding-inline: 12px;
  }
}

@media (width <= #{$lg}) {
  .sidebar {
    --brand-width: 141px;
  }

  .side-top {
    padding-inline: 3px;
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
    padding: 11px 18px;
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
    padding-top: 12px;
  }

  .account-panel {
    margin-top: 10px;
    padding-block: 12px 2px;
  }
}
</style>
