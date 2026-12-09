<script setup lang="ts">
import { NuxtLink } from '#components'
import { ArrowRight, CodeXml, Menu, X } from '@lucide/vue'

/** The website uses its own root. A standalone notebook passes null. */
const { siteRoot = '/' } = defineProps<{ siteRoot?: string | null }>()
defineEmits<{ about: [] }>()

const carnetLinks = useCarnetLinks()
const route = useRoute()
const menu = ref(false)
const onWebsite = computed(() => siteRoot === '/')
const homeLabel = computed(() => siteRoot ? 'Café Latte, accueil' : 'Café Latte, mon carnet')
const discovery = [
  { path: '#fonctionnalites', title: 'Fonctionnalités' },
  { path: 'tarifs', title: 'Tarifs' },
  { path: 'faq', title: 'Questions fréquentes', shortTitle: 'FAQ' }
]
watch(() => route.fullPath, () => {
  menu.value = false
})
</script>

<template>
  <div class="public-site">
    <a
      class="skip"
      href="#page-content"
    >Aller au contenu</a>
    <header class="public-header">
      <div class="public-nav">
        <NuxtLink
          :to="siteRoot || '/carnet'"
          :aria-label="homeLabel"
        ><LatteBrand /></NuxtLink>
        <button
          class="public-menu"
          type="button"
          aria-controls="public-links"
          :aria-expanded="menu"
          :aria-label="menu ? 'Fermer le menu' : 'Ouvrir le menu'"
          @click="menu = !menu"
        >
          <X v-if="menu" /><Menu v-else />
        </button>
        <nav
          id="public-links"
          :class="{ open: menu }"
          aria-label="Navigation principale"
        >
          <template v-if="siteRoot">
            <NuxtLink
              v-for="link in discovery"
              :key="link.path"
              :to="siteRoot + link.path"
              :active-class="link.path.startsWith('#') ? '' : undefined"
              :exact-active-class="link.path.startsWith('#') ? '' : undefined"
              :aria-current="onWebsite && route.path === '/' && route.hash === link.path ? 'location' : undefined"
              @click="menu = false"
            >{{ link.shortTitle ?? link.title }}</NuxtLink>
          </template>
          <button
            v-else
            type="button"
            class="about-link"
            aria-haspopup="dialog"
            @click="$emit('about')"
          >
            À propos
          </button>
          <NuxtLink
            class="public-login"
            :to="carnetLinks.signIn"
            :external="onWebsite"
            @click="menu = false"
          >Connexion</NuxtLink>
          <Button
            :as="NuxtLink"
            class="bordered"
            :to="carnetLinks.signUp"
            :external="onWebsite"
            @click="menu = false"
          >
            Créer mon carnet<ArrowRight :size="15" />
          </Button>
        </nav>
      </div>
    </header>
    <main
      id="page-content"
      tabindex="-1"
    >
      <slot />
    </main>
    <footer class="public-footer">
      <div class="footer-about">
        <NuxtLink
          :to="siteRoot || '/carnet'"
          :aria-label="homeLabel"
        ><LatteBrand /></NuxtLink>
        <p>Un carnet libre pour les enseignants, sous licence MIT.</p>
        <a
          class="footer-source"
          :href="sourceCode.url"
          target="_blank"
          rel="noopener"
        ><CodeXml :size="16" />Code source sur La Forge des communs numériques éducatifs</a>
      </div>
      <nav aria-label="Pied de page">
        <div>
          <h2>Découvrir</h2>
          <template v-if="siteRoot">
            <NuxtLink
              v-for="link in discovery"
              :key="link.path"
              :to="siteRoot + link.path"
            >{{ link.title }}</NuxtLink>
          </template>
          <button
            v-else
            type="button"
            class="about-link"
            aria-haspopup="dialog"
            @click="$emit('about')"
          >
            À propos
          </button>
        </div>
        <div>
          <h2>Mon carnet</h2>
          <NuxtLink
            :to="carnetLinks.signUp"
            :external="onWebsite"
          >Créer mon carnet</NuxtLink>
          <NuxtLink
            :to="carnetLinks.signIn"
            :external="onWebsite"
          >Connexion</NuxtLink>
          <NuxtLink
            :to="carnetLinks.local"
            :external="onWebsite"
          >Carnet local</NuxtLink>
        </div>
        <div>
          <h2>Informations</h2>
          <NuxtLink
            :to="carnetLinks.privacy"
            :external="onWebsite"
          >Confidentialité</NuxtLink>
          <NuxtLink
            :to="carnetLinks.terms"
            :external="onWebsite"
          >Conditions d’utilisation</NuxtLink>
          <a
            :href="sourceCode.url"
            target="_blank"
            rel="noopener"
          >Code source</a>
        </div>
      </nav>
    </footer>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/typography';
@use '@cafe-latte/web/styles/breakpoints' as *;

.about-link {
  width: fit-content;
  padding: 0;
  text-align: start;
}

.public-header {
  border-bottom: 1px solid var(--line);
  background: var(--paper);
}

.public-nav {
  min-height: 82px;
  display: flex;
  align-items: center;
  gap: var(--space-6);
  justify-content: space-between;

  nav {
    display: flex;
    align-items: center;
    gap: var(--space-6);
  }

  nav > :is(a:not(.button), .about-link) {
    font-size: var(--text-control);
    font-weight: var(--weight-medium);
    color: var(--ink);
  }

  nav > :is(a:not(.button), .about-link):hover,
  nav > a.router-link-exact-active:not(.button),
  nav > a[aria-current='location'] {
    color: var(--espresso);
    text-decoration: underline;
    text-underline-offset: 5px;
  }

  .public-login {
    border-left: 1px solid var(--line);
    padding-left: var(--space-6);
  }

  .button {
    min-height: 43px;
    padding-block: var(--space-3);
  }
}

.public-menu {
  display: none;
}

.public-footer {
  --brand-width: 145px;

  border-top: 1px solid var(--line);
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: var(--space-10);
  padding: var(--space-8) 0 var(--space-10);

  nav {
    display: grid;
    grid-template-columns: repeat(3, auto);
    align-items: start;
    gap: var(--space-5) 56px;

    > div {
      display: grid;
      gap: var(--space-2);
    }

    a,
    .about-link {
      font-size: var(--text-sm);
      font-weight: var(--weight-medium);
      color: var(--ink);
    }
  }

  :is(a, .about-link):hover {
    color: var(--espresso);
    text-decoration: underline;
    text-underline-offset: 5px;
  }

  h2 {
    @include typography.menu-type(700);

    font-size: var(--text-body);
    letter-spacing: 0;
    color: var(--espresso);
    margin-bottom: var(--space-1);
  }
}

.footer-about {
  display: grid;
  gap: var(--space-3);

  p {
    color: var(--muted);
    font-size: var(--text-md);
    line-height: 1.5;
  }
}

.footer-source {
  display: inline-flex;
  align-items: center;
  gap: var(--space-2);
  width: fit-content;
  font-size: var(--text-md);
  font-weight: var(--weight-semibold);
  color: var(--espresso);
}

@media (width <= #{$public-wide}) {
  .public-nav nav {
    gap: var(--space-4);
  }

  .public-footer nav {
    gap: var(--space-5) var(--space-8);
  }
}

@media (width <= #{$public-compact}) {
  .public-menu {
    display: grid;
    place-items: center;
    border: 1px solid var(--line);
    border-radius: var(--radius-md);
    width: 38px;
    height: 36px;
    color: var(--espresso);
  }

  .public-nav {
    --brand-width: 146px;

    min-height: 64px;
    position: relative;
    flex-wrap: wrap;
    gap: 0;

    nav {
      width: 100%;
      display: none;
      flex-direction: column;
      align-items: stretch;
      gap: var(--space-1);
      padding-bottom: var(--space-3);
    }

    nav.open {
      display: flex;
    }

    nav > a,
    .about-link,
    .public-login {
      border: 0;
      padding: var(--space-2) var(--space-1);
    }

    nav > a.button {
      width: fit-content;
      padding: var(--space-2) var(--space-4);
    }
  }

  .public-footer {
    flex-direction: column;
    gap: var(--space-8);

    nav {
      width: 100%;
      grid-template-columns: repeat(2, minmax(0, 1fr));
    }
  }
}

.skip:focus {
  position: fixed;
  z-index: 10;
  top: 8px;
  left: 8px;
  padding: var(--space-3);
  background: var(--page);
}
</style>
