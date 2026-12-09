<script setup lang="ts">
import { CircleUserRound } from '@lucide/vue'
import { sectionNames, type AgendaEntry } from '@cafe-latte/web/notebook'

// Wall times keep the example on the same school day during prerendering and hydration.
const dates = Array.from({ length: 7 }, (_, i) => new Date(2026, 9, 12 + i, 12))
const today = dates[1]!
const selectedIndex = ref(1)
const selected = computed(() => dates[selectedIndex.value]!)
const week: AgendaEntry[][] = [
  [
    {
      id: 'fractions',
      kind: 'lesson',
      start: '2026-10-12T08:00',
      end: '2026-10-12T08:55',
      title: 'Mathématiques',
      group: '6ᵉ B',
      location: '203',
      lessonTitle: 'Fractions et partages',
      filled: true
    },
    {
      id: 'paralleles',
      kind: 'lesson',
      start: '2026-10-12T14:00',
      end: '2026-10-12T14:55',
      title: 'Mathématiques',
      group: '5ᵉ A',
      location: '201',
      lessonTitle: 'Droites parallèles',
      filled: true
    }
  ],
  [
    {
      id: 'triangles',
      kind: 'lesson',
      start: '2026-10-13T09:00',
      end: '2026-10-13T09:55',
      title: 'Mathématiques',
      group: '5ᵉ B',
      location: '203',
      lessonTitle: 'Triangles et constructions',
      filled: true
    },
    {
      id: 'reunion',
      kind: 'meeting',
      start: '2026-10-13T16:30',
      end: '2026-10-13T17:30',
      title: 'Réunion pédagogique',
      group: '4ᵉ A',
      location: 'Salle des profs'
    }
  ],
  [
    {
      id: 'relatifs',
      kind: 'lesson',
      start: '2026-10-14T10:00',
      end: '2026-10-14T10:55',
      title: 'Mathématiques',
      group: '5ᵉ A',
      location: '201',
      lessonTitle: 'Les nombres relatifs',
      filled: true
    }
  ],
  [
    {
      id: 'calcul',
      kind: 'lesson',
      start: '2026-10-15T11:00',
      end: '2026-10-15T11:55',
      title: 'Mathématiques',
      group: '4ᵉ A',
      location: '203',
      lessonTitle: 'Calcul littéral',
      filled: true
    }
  ],
  [
    {
      id: 'comparer',
      kind: 'lesson',
      start: '2026-10-16T09:00',
      end: '2026-10-16T09:55',
      title: 'Mathématiques',
      group: '6ᵉ B',
      location: '203',
      lessonTitle: 'Comparer des fractions',
      filled: true
    },
    {
      id: 'conseil',
      kind: 'council',
      start: '2026-10-16T16:30',
      end: '2026-10-16T17:30',
      title: 'Conseil de classe',
      group: '3ᵉ C',
      location: '102'
    }
  ],
  [], []
]
const entries = computed(() => week[selectedIndex.value]!)
</script>

<template>
  <section
    aria-label="Exemple interactif de la vue Jour du carnet"
    class="public-preview"
  >
    <div class="preview-workspace">
      <div
        class="preview-sidebar"
        aria-hidden="true"
      >
        <LatteBrand inverse />
        <NotebookNavigation illustration="agenda" />
        <span class="preview-account"><CircleUserRound :size="16" />{{ sectionNames.account }}</span>
      </div>
      <div class="preview-main">
        <div class="preview-agenda">
          <NotebookHeading
            section="agenda"
            :today="today"
            heading-tag="h2"
          />
          <AgendaPeriodControls
            :first="selectedIndex === 0"
            :last="selectedIndex === dates.length - 1"
            @step="selectedIndex += $event"
            @today="selectedIndex = dates.indexOf(today)"
          />
          <AgendaDayStrip
            :dates="dates"
            :selected="selected"
            :today="today"
            :occupied="date => !!week[dates.indexOf(date)]?.length"
            @select="selectedIndex = dates.indexOf($event)"
          />
          <AgendaSheet
            :day="selected"
            :count="entries.length"
            heading-tag="h3"
            aria-live="polite"
          >
            <AgendaDayTimeline
              :key="selectedIndex"
              :day="selected"
              :entries="entries"
            />
          </AgendaSheet>
        </div>
      </div>
    </div>
  </section>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.public-preview {
  container-type: inline-size;
  min-width: 0;
}

.preview-workspace {
  display: grid;
  grid-template-columns: 8.6rem minmax(0, 1fr);
  overflow: clip;
  border: 1px solid var(--control-border);
  border-radius: var(--radius-lg);
  background: var(--paper);
  box-shadow: 0 3px 0 var(--line), 0 16px 32px -22px color-mix(in srgb, var(--roast) 40%, transparent);
}

.preview-sidebar {
  display: flex;
  flex-direction: column;
  padding: var(--space-5) var(--space-2) var(--space-3);
  color: var(--on-chrome, var(--foam));
  background: var(--chrome, var(--espresso));

  .brand {
    width: 91%;
    height: auto;
    margin: 0 auto var(--space-6);
  }

  .notebook-navigation {
    zoom: 0.73;
  }
}

.preview-account {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding: var(--space-3) var(--space-1) 0;
  margin-top: auto;
  border-top: 1px solid color-mix(in srgb, var(--on-chrome-muted, var(--latte)) 18%, transparent);
  font-size: var(--text-xs);
}

.preview-main {
  min-width: 0;
  padding: clamp(12px, 3.5cqi, 24px);
}

.preview-agenda {
  --section-title-size: 2.9rem;

  zoom: 0.78;

  .page-heading {
    margin-bottom: var(--space-4);
  }

  .day-sheet {
    min-height: 21rem;
  }
}

@container (width < 460px) {
  .preview-workspace {
    grid-template-columns: 1fr;
  }

  .preview-sidebar {
    padding: var(--space-2) var(--space-3);

    .brand {
      width: 74px;
      margin: 0;
    }

    .notebook-navigation, .preview-account {
      display: none;
    }
  }
}

@media (width <= #{$public-compact}) {
  .public-preview {
    width: 100%;
    max-width: 560px;
    margin-inline: auto;
  }
}

@media (prefers-reduced-motion: no-preference) {
  .public-preview {
    animation: settle 0.8s cubic-bezier(0.2, 0.8, 0.2, 1) both;
  }

  .preview-agenda :deep(.timeline-service) {
    animation: write-in 0.45s ease-out both;

    &:nth-child(1) {
      animation-delay: 0.06s;
    }

    &:nth-child(2) {
      animation-delay: 0.14s;
    }
  }
}

@keyframes settle {
  from {
    opacity: 0;
    transform: translateY(26px);
  }
}

@keyframes write-in {
  from {
    opacity: 0;
    transform: translateY(8px);
  }
}
</style>
