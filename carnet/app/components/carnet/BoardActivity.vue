<script setup lang="ts">
import { Check, ChevronLeft, ChevronRight, RotateCcw, Shuffle } from '@lucide/vue'
import { type BoardPlay, type BoardWidget, currentGroups, drawNext, drawRound, formGroups, stepList } from '#shared/board-layout'
import { voices } from '~/utils/board-widgets'

const props = defineProps<{ widget: BoardWidget }>()
const emit = defineEmits<{ update: [BoardPlay] }>()
const voice = computed(() => props.widget.voice ?? 'silent')
const round = computed(() => drawRound(props.widget.text, props.widget.drawn))
const groups = computed(() => currentGroups(props.widget))
const members = computed(() => drawRound(props.widget.text).remaining.length)
const plan = computed(() => stepList(props.widget))
</script>

<template>
  <div
    v-if="widget.type === 'voice'"
    class="activity"
  >
    <strong aria-live="polite">{{ voices[voice].label }}</strong>
    <div
      class="levels"
      role="group"
      aria-label="Niveau de voix attendu"
    >
      <button
        v-for="(level, key) in voices"
        :key="key"
        type="button"
        :aria-label="level.label"
        :title="level.label"
        :aria-pressed="voice === key"
        @click="emit('update', { voice: key })"
      >
        <component
          :is="level.icon"
          :size="20"
        />
      </button>
    </div>
  </div>
  <div
    v-else-if="widget.type === 'draw'"
    class="activity"
  >
    <strong aria-live="polite">{{ round.selected.at(-1) ?? (round.remaining.length ? 'À qui le tour ?' : 'Liste vide') }}</strong>
    <span
      v-if="round.remaining.length || round.selected.length"
      class="progress"
    >
      {{ round.remaining.length ? round.selected.length + ' sur ' + (round.remaining.length + round.selected.length) : 'Tour terminé' }}
    </span>
    <button
      v-if="round.remaining.length || !round.selected.length"
      type="button"
      class="action"
      :disabled="!round.remaining.length"
      @click="emit('update', { drawn: drawNext(widget) })"
    >
      <Shuffle :size="16" /> Tirer au sort
    </button>
    <button
      v-else
      type="button"
      class="action"
      @click="emit('update', { drawn: [] })"
    >
      <RotateCcw :size="16" /> Nouveau tour
    </button>
  </div>
  <div
    v-else-if="widget.type === 'groups'"
    class="activity"
  >
    <ol
      v-if="groups.length"
      class="groups"
      aria-live="polite"
    >
      <li
        v-for="(group, index) in groups"
        :key="index"
      >
        <b>Groupe {{ index + 1 }}</b>
        <span>{{ group.join(', ') }}</span>
      </li>
    </ol>
    <span
      v-else
      class="progress"
    >{{ members ? members + (members === 1 ? ' nom' : ' noms') + ' dans la liste' : 'Liste vide' }}</span>
    <button
      type="button"
      class="action"
      :disabled="members < 2"
      @click="emit('update', { groups: formGroups(widget) })"
    >
      <Shuffle :size="16" /> {{ groups.length ? 'Nouveaux groupes' : 'Former les groupes' }}
    </button>
  </div>
  <div
    v-else-if="widget.type === 'steps'"
    class="activity"
  >
    <ol
      v-if="plan.steps.length"
      class="steps"
    >
      <li
        v-for="(step, index) in plan.steps"
        :key="index"
        :class="{ done: index < plan.current, current: index === plan.current }"
        :aria-current="index === plan.current ? 'step' : undefined"
      >
        <span class="mark"><Check
          v-if="index < plan.current"
          :size="14"
          aria-label="Terminée"
        /><template v-else>{{ index + 1 }}</template></span>{{ step }}
      </li>
    </ol>
    <span
      v-else
      class="progress"
    >Aucune étape</span>
    <div
      v-if="plan.steps.length > 1"
      class="step-actions"
    >
      <button
        type="button"
        aria-label="Étape précédente"
        :disabled="plan.current === 0"
        @click="emit('update', { step: plan.current - 1 })"
      >
        <ChevronLeft :size="18" />
      </button>
      <span
        class="progress"
        aria-live="polite"
      >Étape {{ plan.current + 1 }} sur {{ plan.steps.length }}</span>
      <button
        type="button"
        aria-label="Étape suivante"
        :disabled="plan.current === plan.steps.length - 1"
        @click="emit('update', { step: plan.current + 1 })"
      >
        <ChevronRight :size="18" />
      </button>
    </div>
  </div>
</template>

<style scoped lang="scss">
.activity {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  justify-items: center;
  gap: .5em;
  width: 100%;
  max-width: 100%;
  color: var(--module-label);
  font-size: var(--activity-controls, clamp(.82rem, 1vw, 1rem));

  strong {
    font: 400 var(--activity-size, clamp(.82rem, 13cqw, 2.5rem)) / 1.08 var(--serif);
    color: var(--ink);
    max-width: 100%;
    overflow-wrap: anywhere;
  }

  button {
    display: inline-flex;
    justify-content: center;
    align-items: center;
    min-height: max(28px, 2.1em);
    border-radius: var(--radius-sm);
    font-size: inherit;
    color: var(--module-label);
    background: var(--page);

    &:enabled:hover:not([aria-pressed='true']) {
      background: var(--foam);
    }

    svg {
      width: 1.25em;
      height: 1.25em;
    }
  }
}

.progress {
  font-variant-numeric: tabular-nums;
  font-size: .88em;
}

.levels {
  display: inline-flex;
  max-width: 100%;
  border: 1px solid var(--line);
  border-radius: var(--radius-md);
  background: var(--page);
  padding: 2px;

  button {
    width: 2.5em;
    min-width: 0;
    padding: 0;
    border: 0;

    &[aria-pressed='true'] {
      color: #fff;
      background: var(--board-slate);
    }
  }
}

.action {
  font: inherit;
  gap: .45em;
  border: 1px solid var(--control-border);
  padding: .3em .7em;
}

.groups,
.steps {
  margin: 0;
  padding: 0;
  list-style: none;
  font-size: var(--module-text);
  color: var(--ink);
}

.groups {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(9em, 100%), 1fr));
  gap: .4em;
  width: 100%;

  li {
    display: grid;
    align-content: start;
    gap: .1em;
    padding: .4em .6em;
    border-radius: var(--radius-md);
    background: color-mix(in srgb, var(--page) 75%, transparent);
    text-align: start;
    overflow-wrap: break-word;
    hyphens: auto;
  }

  b {
    font: 600 var(--module-caption) var(--sans);
    color: var(--module-label);
  }
}

.steps {
  display: grid;
  gap: .3em;
  justify-self: stretch;
  max-width: 34em;
  margin-inline: auto;
  text-align: start;

  li {
    display: flex;
    align-items: baseline;
    gap: .55em;
    padding: .25em .5em;
    border-radius: var(--radius-md);
    overflow-wrap: break-word;
    hyphens: auto;
  }

  .mark {
    display: inline-grid;
    place-items: center;
    flex: none;
    width: 1.6em;
    height: 1.6em;
    border-radius: 50%;
    border: 1px solid var(--control-border);
    font: 600 .75em var(--sans);
    color: var(--module-label);
    background: var(--page);
  }

  .done {
    color: var(--muted);

    .mark {
      border-color: transparent;
      background: var(--latte);
    }
  }

  .current {
    background: var(--page);
    font-weight: var(--weight-semibold);

    .mark {
      border-color: var(--roast);
      color: var(--page);
      background: var(--roast);
    }
  }
}

.step-actions {
  display: flex;
  align-items: center;
  gap: .6em;

  button {
    width: 2.2em;
    padding: 0;
    border: 1px solid var(--control-border);
  }
}

// Read the voice level and its controls side by side on a low, wide card.
@container module-frame (min-width: 16rem) and (min-aspect-ratio: 5 / 2) {
  .activity:has(.levels) {
    display: flex;
    align-items: center;
    justify-content: center;
    flex-wrap: wrap;
  }
}

// Short modules of a free layout only show the step in progress, and the groups as a compact list.
@container (max-height: 14rem) {
  .steps li:not(.current) {
    display: none;
  }

  .groups li {
    padding-block: .15em;
  }
}
</style>
