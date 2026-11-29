<script setup lang="ts">
import { RotateCcw, Shuffle } from '@lucide/vue'
import { type BoardWidget, drawNext, drawRound } from '#shared/board-layout'
import { voices } from '~/utils/board-widgets'

const props = defineProps<{ widget: BoardWidget }>()
const emit = defineEmits<{ update: [Pick<BoardWidget, 'voice' | 'drawn'>] }>()
const voice = computed(() => props.widget.voice ?? 'silent')
const round = computed(() => drawRound(props.widget.text, props.widget.drawn))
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
    v-else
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
      class="draw-button"
      :disabled="!round.remaining.length"
      @click="emit('update', { drawn: drawNext(widget) })"
    >
      <Shuffle :size="16" /> Tirer au sort
    </button>
    <button
      v-else
      type="button"
      class="draw-button"
      @click="emit('update', { drawn: [] })"
    >
      <RotateCcw :size="16" /> Nouveau tour
    </button>
  </div>
</template>

<style scoped lang="scss">
.activity {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  justify-items: center;
  gap: .5em;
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
    border-radius: 6px;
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
  border-radius: 8px;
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

.draw-button {
  font: inherit;
  gap: .45em;
  border: 1px solid var(--control-border);
  padding: .3em .7em;
}
</style>
