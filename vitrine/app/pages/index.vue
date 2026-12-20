<script setup lang="ts">
import { NuxtLink } from '#components'
import { ArrowRight, Check, CodeXml } from '@lucide/vue'

const carnetLinks = useCarnetLinks()
const highlights = ['Utilisable hors ligne', 'Synchronisation facultative', 'Export en PDF', 'Logiciel libre']
const scenes = [
  {
    time: '7 h 45',
    title: 'Préparer la séance',
    text: 'Ouvrez le cours dans votre agenda. Retrouvez le travail donné la séance passée, ce que vous avez prévu de faire, et ce que vous ne devez pas oublier. Si vous utilisez PRONOTE, vous pouvez aussi relier votre cahier de textes.',
    tags: ['Agenda', 'Cahier de textes', 'Pense-bête'],
    art: resolveComponent('SceneLesson')
  },
  {
    time: '10 h 00',
    title: 'Projeter en classe',
    text: 'Une horloge, un minuteur et la consigne, en grand pour toute la classe. Fond d\'écran sobre, utile pour la concentration.',
    tags: ['Écran de classe', 'Minuteur'],
    art: resolveComponent('SceneBoard')
  },
  {
    time: '17 h 30',
    title: 'Retrouver sa journée',
    mobile: true,
    text: 'Ouvrez le carnet sur votre téléphone et ajoutez un rendez-vous à votre calendrier. Avec un compte, suivez aussi les changements de votre emploi du temps.',
    tags: ['Android et iOS', 'Calendrier iCal', 'Rappels'],
    art: resolveComponent('ScenePhone')
  }
]
// Each illustration plays once, the first time it scrolls into view.
const seen = ref<boolean[]>(scenes.map(() => false))
const sceneElements = ref<HTMLElement[]>([])
let observer: IntersectionObserver | undefined
onMounted(() => {
  if (!('IntersectionObserver' in window)) {
    seen.value = scenes.map(() => true)
    return
  }
  observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (!entry.isIntersecting) {
          continue
        }
        seen.value[Number((entry.target as HTMLElement).dataset.index)] = true
        observer?.unobserve(entry.target)
      }
    },
    { threshold: 0.35 }
  )
  sceneElements.value.forEach(element => observer!.observe(element))
})
onBeforeUnmount(() => observer?.disconnect())
usePublicPageSeo({
  title: homeTitle,
  description: introduction
})
</script>

<template>
  <PublicFrame>
    <div class="public-width hero home-hero">
      <div class="hero-copy">
        <h1>{{ tagline }}.</h1>
        <p>{{ introduction }}</p>
        <div class="public-actions">
          <Button
            :href="carnetLinks.signUp"
            as="a"
          >
            Créer mon carnet<ArrowRight :size="17" />
          </Button><Button
            :as="NuxtLink"
            variant="link"
            to="/tarifs"
          >
            Voir les formules
          </Button>
        </div>
        <ul class="hero-points">
          <li
            v-for="point in highlights"
            :key="point"
          >
            <Check :size="15" />{{ point }}
          </li>
        </ul>
      </div>
      <CarnetPreview />
    </div>

    <section
      id="fonctionnalites"
      class="day"
      aria-labelledby="day-title"
    >
      <div class="public-width">
        <h2 id="day-title">
          Une journée avec Café Latte
        </h2>
        <article
          v-for="(scene, index) in scenes"
          :key="scene.time"
          ref="sceneElements"
          :data-index="index"
          class="scene"
          :class="{ 'is-playing': seen[index] }"
        >
          <div class="scene-art">
            <component :is="scene.art" />
          </div>
          <div class="scene-copy">
            <time>{{ scene.time }}</time>
            <h3>{{ scene.title }}</h3>
            <p>{{ scene.text }}</p>
            <Button
              v-if="scene.mobile"
              :as="NuxtLink"
              to="/faq#telecharger-application"
            >
              Installer le carnet sur téléphone<ArrowRight :size="17" />
            </Button>
            <ul class="scene-tags">
              <li
                v-for="tag in scene.tags"
                :key="tag"
              >
                {{ tag }}
              </li>
            </ul>
          </div>
        </article>
      </div>
    </section>

    <section class="public-width free-strip">
      <CodeXml
        :size="30"
        :stroke-width="1.5"
      />
      <p>
        <strong>Logiciel libre sous licence MIT.</strong>
        <br>Sans publicité, sans mesure d’audience, et auto-hébergeable.
      </p>
      <Button
        as="a"
        variant="outlined"
        :href="sourceCode.url"
        target="_blank"
        rel="noopener"
      >
        Voir le code source
      </Button>
    </section>
  </PublicFrame>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/typography';
@use '@cafe-latte/web/styles/breakpoints' as *;

// The home page opening: its title, actions and the points under them.
.hero {
  display: grid;
  grid-template-columns: 0.94fr 1.06fr;
  align-items: center;
  gap: clamp(45px, 6.6vw, 104px);
  padding-block: clamp(55px, 7vw, 105px);
}

.hero-copy {
  padding-bottom: var(--space-3);

  h1 {
    font-size: clamp(3.4rem, 7vw, 6rem);
    line-height: 0.9;
    max-width: 13ch;
    text-wrap: balance;
    color: var(--espresso);
  }

  p {
    margin: var(--space-6) 0;
    max-width: 44ch;
    color: var(--roast);
    font-size: clamp(1rem, 1.45vw, 1.2rem);
    line-height: 1.55;
  }
}

.public-actions {
  display: flex;
  align-items: center;
  gap: var(--space-5);
  flex-wrap: wrap;

  .button {
    min-height: 43px;
    padding-block: var(--space-3);
  }

  .text-button {
    font-size: var(--text-control);
  }
}

.hero-points {
  list-style: none;
  padding: 0;
  margin: var(--space-6) 0 0;
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2) var(--space-5);

  li {
    display: inline-flex;
    align-items: center;
    gap: var(--space-2);
    font-size: var(--text-md);
    font-weight: var(--weight-medium);
    color: var(--ink);
  }

  svg {
    color: var(--roast);
  }
}

@media (width <= #{$public-wide}) {
  .hero {
    gap: var(--space-8);
  }
}

@media (width <= #{$public-compact}) {
  .hero {
    grid-template-columns: 1fr;
    gap: var(--space-8);
    padding-block: var(--space-10) 45px;
  }

  .hero-copy {
    padding-bottom: 0;

    p {
      margin: var(--space-4) 0 var(--space-5);
    }
  }
}

@media (width <= #{$sm}) {
  .public-actions {
    gap: var(--space-3);
  }
}

// The day told in three scenes, then the strip about the free notebook.
.day {
  background: var(--foam);
  border-block: 1px solid var(--latte);
  padding-block: clamp(48px, 7vw, 100px);

  h2 {
    font-size: clamp(2.1rem, 4vw, 3.4rem);
    line-height: 1.05;
    color: var(--espresso);
    text-align: center;
    margin-bottom: clamp(28px, 5vw, 64px);
  }
}

.scene {
  display: grid;
  grid-template-columns: minmax(0, 1.2fr) minmax(0, 0.8fr);
  align-items: center;
  gap: clamp(28px, 6vw, 96px);

  & + .scene {
    margin-top: clamp(40px, 6vw, 88px);
  }

  &:nth-of-type(even) {
    grid-template-columns: minmax(0, 0.8fr) minmax(0, 1.2fr);

    .scene-art {
      order: 2;
    }
  }
}

// The three scenes sit on the same card, slightly raised from the section in both themes.
.scene-art {
  --scene-surface: var(--paper);

  border-radius: var(--radius-xl);
  padding: clamp(14px, 3vw, 34px);
  background: var(--scene-surface);
  box-shadow: inset 0 0 0 1px var(--line);
}

@media (prefers-color-scheme: dark) {
  .scene-art {
    --scene-surface: color-mix(in srgb, var(--foam) 91%, var(--espresso));
  }
}

.scene-svg {
  display: block;
  width: 100%;
  height: auto;
}

.scene-copy {
  time {
    @include typography.menu-type(700);

    font-size: var(--text-lg);
    color: var(--roast);
  }

  h3 {
    @include typography.menu-type;

    font-size: clamp(1.9rem, 3.2vw, 2.7rem);
    line-height: 1.05;
    color: var(--espresso);
    margin: var(--space-1) 0 var(--space-3);
  }

  p {
    color: var(--roast);
    font-size: var(--text-body);
    line-height: 1.6;
    max-width: 36ch;
  }

  .button {
    margin-block-start: var(--space-5);
    text-wrap: balance;

    svg {
      flex: none;
    }
  }
}

.scene-tags {
  list-style: none;
  padding: 0;
  margin: var(--space-5) 0 0;
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);

  li {
    padding: var(--space-1) var(--space-3);
    border-radius: var(--radius-pill);
    background: var(--page);
    border: 1px solid var(--line);
    font-size: var(--text-sm);
    font-weight: var(--weight-medium);
    color: var(--ink);
  }
}

.free-strip {
  display: flex;
  align-items: center;
  gap: var(--space-5);
  padding-block: clamp(34px, 5vw, 60px);

  > svg {
    flex: none;
    color: var(--muted);
  }

  p {
    color: var(--roast);
    line-height: 1.55;
    max-width: 68ch;
  }

  strong {
    color: var(--ink);
    font-weight: var(--weight-bold);
  }

  .button {
    margin-left: auto;
    flex: none;
  }
}

@media (width <= #{$public-compact}) {
  .scene,
  .scene:nth-of-type(even) {
    grid-template-columns: 1fr;
    gap: var(--space-5);

    .scene-art {
      order: 0;
    }
  }

  .day h2 {
    text-align: left;
  }

  .free-strip {
    flex-wrap: wrap;

    .button {
      margin-left: 0;
    }
  }
}
</style>
