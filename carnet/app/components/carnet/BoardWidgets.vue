<script setup lang="ts">
import { Clock3, Pause, Play, RotateCcw, SquarePen, Timer } from '@lucide/vue'
import { formatDate, hour } from '~/utils/planner'

/** One module of a classroom screen. */
export interface BoardWidget {
  id: string
  type: 'clock' | 'timer' | 'instruction'
  text?: string
  minutes?: number
}

const props = defineProps<{
  widgets: BoardWidget[]
  columns: number
  now: Date
  /** Full-screen projection uses larger type and short control labels. */
  projected?: boolean
  duration: (widget: BoardWidget) => string
  running: (widget: BoardWidget) => boolean
}>()
const emit = defineEmits<{ toggle: [BoardWidget], reset: [string] }>()
const labels = { clock: 'Horloge', timer: 'Minuteur', instruction: 'Consigne' } as const
const icons = { clock: Clock3, timer: Timer, instruction: SquarePen }
const heading = computed(() => props.projected ? 'h2' : 'h3')
</script>

<template>
  <div
    class="widget-grid"
    :class="{ projected }"
    :style="{ '--cols': columns }"
  >
    <section
      v-for="w in widgets"
      :key="w.id"
      class="widget"
      :class="'module-' + w.type"
    >
      <component :is="heading">
        <component
          :is="icons[w.type]"
          :size="projected ? 24 : 17"
        />{{ labels[w.type] }}
      </component>
      <template v-if="w.type === 'clock'">
        <strong>{{ hour(now) }}</strong><small>{{
          projected ? formatDate(now, { dateStyle: 'full' }) : formatDate(now, { weekday: 'long', day: 'numeric', month: 'long' })
        }}</small>
      </template>
      <template v-else-if="w.type === 'timer'">
        <strong>{{ duration(w) }}</strong>
        <div class="timer-actions">
          <button
            :aria-label="running(w) ? 'Mettre en pause' : 'Démarrer le minuteur'"
            @click="emit('toggle', w)"
          >
            <Pause
              v-if="running(w)"
              :size="projected ? 22 : 16"
            /><Play
              v-else
              :size="projected ? 22 : 16"
            />
          </button><button
            aria-label="Réinitialiser le minuteur"
            @click="emit('reset', w.id)"
          >
            <RotateCcw :size="projected ? 20 : 15" />
          </button>
        </div>
      </template>
      <p v-else>
        {{ w.text || (projected ? '' : 'Rédigez votre consigne ci-dessous.') }}
      </p>
    </section>
  </div>
</template>

<style scoped lang="scss">
.widget-grid {
  display: grid;
  grid-template-columns: repeat(var(--cols), minmax(0, 1fr));
  gap: 14px;
  margin-top: 17px;
}

.widget {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  text-align: center;
  gap: 7px;
  min-width: 0;
  min-height: 145px;
  border-radius: 9px;
  padding: 15px;
  color: var(--ink);
  border: 1px solid var(--line);
  background: var(--module-surface);

  h3,
  h2 {
    font: 600 0.86rem var(--sans);
    display: flex;
    align-items: center;
    gap: 7px;
    color: var(--module-label);
  }

  > strong {
    font: 400 clamp(2.4rem, 4.6vw, 4.6rem) / 1 var(--serif);
    font-variant-numeric: tabular-nums;
    letter-spacing: -0.06em;
  }

  small {
    color: var(--module-label);
  }

  &.module-instruction p {
    white-space: pre-wrap;
    overflow-wrap: anywhere;
  }
}

.timer-actions {
  display: flex;
  gap: 5px;

  button {
    display: grid;
    place-items: center;
    width: 30px;
    height: 26px;
    background: var(--page);
    border: 1px solid var(--control-border);
    border-radius: 5px;
    color: var(--roast);

    &:hover {
      background: var(--foam);
    }
  }
}

.projected {
  flex: 1;
  min-height: 0;
  grid-auto-rows: minmax(min-content, 1fr);
  margin-top: 3vh;
  gap: 2vw;

  .widget {
    min-height: 140px;
    padding: 2vw;
  }

  .widget h2 {
    font-size: clamp(1rem, 1.7vw, 2rem);
  }

  .widget > strong {
    font-size: clamp(3rem, 8.5vw, 12rem);
  }

  .widget small,
  .widget p {
    font-size: clamp(1.15rem, 2.25vw, 3rem);
  }

  .timer-actions button {
    width: 50px;
    height: 38px;
  }
}

@media (width <= 720px) {
  .projected {
    grid-template-columns: repeat(auto-fit, minmax(min(210px, 100%), 1fr));
  }
}

@media (width <= 465px) {
  .widget-grid:not(.projected) {
    grid-template-columns: repeat(auto-fit, minmax(min(135px, 100%), 1fr));
    gap: 8px;
  }
}
</style>
