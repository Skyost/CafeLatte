<script setup lang="ts">
import { Pause, Play, RotateCcw } from '@lucide/vue'
import { icons, labels } from '~/utils/board-widgets'
import { formatDate } from '~/utils/planner'
import { type BoardFrame, type BoardGuides, type BoardMode, type BoardPlay, type BoardWidget, gridCells } from '#shared/board-layout'
import type { PlannerItem } from '~/composables/useWorkspace'

const props = defineProps<{
  widgets: BoardWidget[]
  columns: number
  cardOpacity: number
  showModuleTitles: boolean
  snap?: boolean
  mode: BoardMode
  now: Date
  /** Full-screen presentation hides the editing handles and empty-state hints. */
  projected?: boolean
  /** The lesson in progress, otherwise the next one of the day. */
  lesson?: { item: PlannerItem, current: boolean }
  /** Remaining time of a timer, or elapsed time of a stopwatch. */
  duration: (widget: BoardWidget) => string
  running: (widget: BoardWidget) => boolean
}>()
const emit = defineEmits<{ openLesson: [PlannerItem], update: [BoardWidget, BoardPlay], toggle: [BoardWidget], reset: [string], adjust: [BoardWidget, number], place: [BoardWidget, BoardFrame] }>()
const heading = computed(() => props.projected ? 'h2' : 'h3')
const minutesFormat = new Intl.DateTimeFormat('fr-FR', { timeStyle: 'short' })
const secondsFormat = new Intl.DateTimeFormat('fr-FR', { timeStyle: 'medium' })
const canvas = useTemplateRef('canvas')
const cells = computed(() => gridCells(props.widgets, props.columns))
/** Module whose handles stay visible after a tap, since touch screens have no hover. */
const selected = ref<string>()
const guides = ref<BoardGuides>({})
function placement(widget: BoardWidget, index: number) {
  if (props.mode === 'free' && widget.frame) {
    const { x, y, width, height } = widget.frame
    return { left: x / 10 + '%', top: y / 10 + '%', width: width / 10 + '%', height: height / 10 + '%' }
  }
  const cell = cells.value[index]!
  return { gridRow: cell.row + 1, gridColumn: (cell.column + 1) + ' / span ' + cell.span }
}
</script>

<template>
  <div
    ref="canvas"
    class="widget-grid"
    :class="{ projected, free: mode === 'free' }"
    :style="{ '--card-opacity': cardOpacity + '%', '--cols': columns, '--rows': (cells.at(-1)?.row ?? 0) + 1 }"
    @pointerdown.self="selected = undefined"
  >
    <section
      v-for="(w, index) in widgets"
      :key="w.id"
      class="widget"
      :class="['module-' + w.type, { selected: selected === w.id }]"
      :style="placement(w, index)"
      :aria-label="showModuleTitles ? undefined : labels[w.type]"
      @pointerdown="selected = w.id"
    >
      <template v-if="mode === 'free' && !projected && w.frame">
        <BoardPlacementHandle
          v-for="action in ['move', 'resize']"
          :key="action"
          :resize="action === 'resize'"
          :canvas="canvas ?? undefined"
          :frame="w.frame"
          :widget="w"
          :widgets="widgets"
          :snap="!!snap"
          :label="labels[w.type] + ' (' + (index + 1) + ')'"
          @guides="guides = $event"
          @change="emit('place', w, $event)"
        />
      </template>
      <component
        :is="heading"
        v-if="showModuleTitles"
      >
        <component
          :is="icons[w.type]"
          :size="24"
        />{{ labels[w.type] }}
      </component>
      <template v-if="w.type === 'clock'">
        <strong :class="{ 'with-seconds': w.showSeconds }">{{ (w.showSeconds ? secondsFormat : minutesFormat).format(now) }}</strong><small>{{
          formatDate(now, { dateStyle: 'full' })
        }}</small>
      </template>
      <BoardAnalogClock
        v-else-if="w.type === 'analog'"
        :now="now"
        :seconds="w.showSeconds"
        :label="(w.showSeconds ? secondsFormat : minutesFormat).format(now)"
      />
      <div
        v-else-if="w.type === 'timer' || w.type === 'stopwatch'"
        :class="w.type === 'timer' ? 'timer-console' : 'stopwatch-console'"
      >
        <BoardTimerDial
          v-if="w.type === 'timer'"
          :time="duration(w)"
          @adjust="emit('adjust', w, $event)"
        />
        <strong v-else>{{ duration(w) }}</strong>
        <div class="timer-actions">
          <button
            :disabled="w.type === 'timer' && duration(w) === '0:00'"
            :aria-label="running(w) ? 'Mettre en pause' : w.type === 'timer' ? 'Démarrer le minuteur' : 'Démarrer le chronomètre'"
            @click="emit('toggle', w)"
          >
            <Pause
              v-if="running(w)"
              :size="22"
            /><Play
              v-else
              :size="22"
            />
          </button><button
            :aria-label="w.type === 'timer' ? 'Réinitialiser le minuteur' : 'Remettre le chronomètre à zéro'"
            @click="emit('reset', w.id)"
          >
            <RotateCcw :size="20" />
          </button>
        </div>
      </div>
      <BoardCountdown
        v-else-if="w.type === 'countdown'"
        :widget="w"
        :now="now"
        :projected="projected"
      />
      <BoardLesson
        v-else-if="w.type === 'lesson'"
        :lesson="lesson"
        :projected="projected"
        @open="emit('openLesson', $event)"
      />
      <BoardQr
        v-else-if="w.type === 'qr'"
        :widget="w"
        :projected="projected"
      />
      <BoardActivity
        v-else-if="w.type !== 'instruction'"
        :widget="w"
        @update="emit('update', w, $event)"
      />
      <p v-else>
        {{ w.text || (projected ? '' : 'Rédigez votre consigne ci-dessous.') }}
      </p>
    </section>
    <template v-if="mode === 'free' && !projected && snap">
      <i
        v-if="guides.x !== undefined"
        class="guide vertical"
        aria-hidden="true"
        :style="{ left: guides.x / 10 + '%' }"
      />
      <i
        v-if="guides.y !== undefined"
        class="guide horizontal"
        aria-hidden="true"
        :style="{ top: guides.y / 10 + '%' }"
      />
    </template>
  </div>
</template>

<style scoped lang="scss">
.widget-grid {
  display: grid;
  grid-template-columns: repeat(var(--cols), minmax(0, 1fr));
  gap: var(--space-4);
}

.widget {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  text-align: center;
  gap: var(--space-2);
  min-width: 0;
  min-height: 145px;
  border-radius: var(--radius-md);
  padding: var(--space-4);
  color: var(--ink);
  border: 1px solid var(--line);
  background: color-mix(in srgb, var(--module-surface) var(--card-opacity), transparent);

  // Sizes shared with the modules drawn by child components.
  --module-display: clamp(2.4rem, calc(4.6 * var(--board-vw)), 4.6rem);
  --module-text: 1rem;
  --module-caption: .9rem;

  &:not(.module-instruction) {
    container-type: inline-size;
  }

  h3,
  h2 {
    font: 600 0.86rem var(--sans);
    display: flex;
    align-items: center;
    gap: var(--space-2);
    color: var(--module-label);
  }

  > strong,
  .stopwatch-console > strong {
    font: 400 var(--module-display) / 1 var(--serif);
    font-variant-numeric: tabular-nums;
    letter-spacing: -0.06em;

    &.with-seconds {
      font-size: min(var(--module-display), 23cqw);
      white-space: nowrap;
    }
  }

  small {
    color: var(--module-label);
  }

  &.module-instruction p {
    white-space: pre-wrap;
    overflow-wrap: anywhere;
  }
}

.stopwatch-console,
.timer-console {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: var(--space-2);
  max-width: 100%;
}

@container (min-width: 14rem) {
  .stopwatch-console,
  .timer-console {
    flex-direction: row;
    gap: clamp(.65rem, 3cqw, 1.75rem);

    .timer-actions {
      flex-direction: column;
    }
  }
}

.timer-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: var(--space-1);

  button {
    display: grid;
    place-items: center;
    width: 30px;
    height: 26px;
    background: var(--page);
    border: 1px solid var(--control-border);
    border-radius: var(--radius-xs);
    color: var(--roast);

    &:hover {
      background: var(--foam);
    }
  }
}

.widget-grid:not(.free) {
  --activity-size: clamp(1.25rem, 13cqw, 6rem);
  --activity-controls: clamp(1rem, calc(1.7 * var(--board-vw)), 2rem);

  flex: 1;
  min-height: 0;
  grid-auto-rows: max-content;
  align-content: safe center;
  overflow: auto;
  gap: clamp(.5rem, calc(1.25 * var(--board-vmin)), 1.5rem);

  .widget {
    --module-display: clamp(2rem, calc(5.4 * var(--board-vw)), 8rem);
    --module-text: clamp(1.15rem, calc(2.25 * var(--board-vw)), 3rem);
    --module-caption: clamp(1rem, calc(1.6 * var(--board-vw)), 2rem);
    --qr-size: min(70cqw, calc(42 * var(--board-vh)));
    --clock-diameter: clamp(8rem, calc(24 * var(--board-vmin)), 18rem);

    min-height: clamp(8.75rem, min(38cqh, 88cqh / var(--rows)), 26rem);
    padding: clamp(.5rem, calc(1.25 * var(--board-vmin)), 1.5rem);
  }

  .widget :is(h2, h3) {
    font-size: clamp(1rem, calc(1.7 * var(--board-vw)), 2rem);
  }

  .widget small {
    font-size: var(--module-caption);
  }

  .module-instruction p {
    font-size: var(--module-text);
  }

  .timer-actions button {
    width: 50px;
    height: 38px;
  }
}

.widget-grid.free {
  --activity-size: clamp(1rem, min(13cqw, 24cqh), 5rem);
  --activity-controls: clamp(.72rem, min(6cqw, 10cqh), 1.5rem);

  display: block;
  position: relative;
  width: 100%;
  height: 100%;

  .widget {
    --module-display: clamp(.9rem, min(26cqw, 43cqh), 9rem);
    --module-text: clamp(.75rem, min(7.5cqw, 14cqh), 2.5rem);
    --module-caption: clamp(.7rem, min(6.5cqw, 12cqh), 1.8rem);
    --qr-size: min(78cqw, 66cqh);
    --clock-diameter: min(90cqw, 76cqh);
    --dial-button: clamp(24px, min(10cqw, 15cqh), 42px);

    position: absolute;
    container: module-frame / size;
    min-height: 0;
    padding: var(--space-1);
    overflow: auto;
    align-items: safe center;
    justify-content: safe center;
    gap: var(--space-1);
  }

  // Reserve space for the heading and both rows of dial controls in shallow frames.
  .module-timer {
    --module-display: clamp(1rem, min(24cqw, 82cqh - 2 * var(--dial-button) - .45rem), 9rem);
  }

  @container (min-width: 9.5rem) {
    .stopwatch-console,
    .timer-console {
      flex-direction: row;
      gap: clamp(.25rem, 2.5cqw, 1rem);
    }

    .timer-actions {
      flex-direction: column;
    }
  }

  .widget p {
    max-width: 36ch;
    padding-inline: 3%;
    font-size: var(--module-text);
  }

  .widget small {
    font-size: var(--module-caption);
  }

  .widget :is(h2, h3) {
    font-size: clamp(.72rem, min(7cqw, 12cqh), 1.5rem);
  }

  .widget :is(h2, h3) svg {
    width: 1.15em;
    height: 1.15em;
  }

  .timer-actions button {
    width: clamp(24px, 14cqw, 48px);
    height: clamp(24px, 18cqh, 38px);
  }

  @container module-frame (min-aspect-ratio: 2 / 1) and (min-width: 13rem) {
    .stopwatch-console .timer-actions {
      flex-flow: row nowrap;
    }
  }

  .stopwatch-console > strong {
    font-size: min(var(--module-display), 18cqw);
  }

  &:not(.projected) .widget:focus-within {
    z-index: 1;
  }

  // Handles only show on the module being placed, so that they never hide the content of the others.
  .widget:not(:hover, :focus-within, .selected) :deep(.placement-handle) {
    opacity: 0;
    pointer-events: none;
  }
}

// Full-width grid cells have room for both playback controls alongside the digits.
@container (min-width: 22rem) {
  .widget .stopwatch-console .timer-actions,
  .widget .timer-console .timer-actions {
    flex-flow: row nowrap;
  }
}

.guide {
  position: absolute;
  z-index: 2;
  pointer-events: none;
  background: var(--page);
  box-shadow: 0 0 0 1px var(--roast);

  &.vertical {
    inset-block: 0;
    width: 1px;
  }

  &.horizontal {
    inset-inline: 0;
    height: 1px;
  }
}

// Keep a landscape editing surface on portrait screens.
@container board-stage (orientation: portrait) {
  .widget-grid.free {
    height: auto;
    aspect-ratio: 16 / 9;
    margin: auto;
  }
}

@container board-scene (max-width: 720px) {
  .widget-grid:not(.free) {
    gap: var(--space-2);

    .widget {
      --module-display: clamp(1.1rem, calc(5 * var(--board-vw)), 2.8rem);
      --module-text: .9rem;
      --module-caption: .8rem;

      padding: var(--space-2);
      overflow-wrap: break-word;
      hyphens: auto;
    }

    .timer-actions {
      flex-wrap: wrap;
      justify-content: center;
    }
  }
}
</style>
