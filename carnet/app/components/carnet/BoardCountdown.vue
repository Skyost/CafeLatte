<script setup lang="ts">
import { type BoardWidget, daysUntil, validDay } from '#shared/board-layout'
import { formatDate } from '~/utils/planner'

const props = defineProps<{ widget: BoardWidget, now: Date, projected?: boolean }>()
const days = computed(() => validDay(props.widget.date) ? daysUntil(props.widget.date, props.now) : undefined)
const event = computed(() => props.widget.text?.trim() || '')
const day = computed(() => {
  if (!validDay(props.widget.date)) {
    return ''
  }
  const [year, month, date] = props.widget.date.split('-').map(Number) as [number, number, number]
  return formatDate(new Date(year, month - 1, date), { weekday: 'long', day: 'numeric', month: 'long' })
})
</script>

<template>
  <div
    v-if="days === undefined"
    class="countdown"
  >
    <span class="caption">{{ projected ? '' : 'Choisissez une date ci-dessous.' }}</span>
  </div>
  <div
    v-else
    class="countdown"
  >
    <strong>{{ days > 0 ? days : days === 0 ? 'Aujourd’hui' : 'Passé' }}</strong>
    <span
      v-if="days > 0"
      class="event"
    >{{ days === 1 ? 'jour' : 'jours' }} {{ event ? 'avant ' + event : days === 1 ? 'restant' : 'restants' }}</span>
    <span
      v-else-if="event"
      class="event"
    >{{ event }}</span>
    <span class="caption">{{ day }}</span>
  </div>
</template>

<style scoped lang="scss">
.countdown {
  display: grid;
  justify-items: center;
  gap: .3em;
  max-width: 100%;
  overflow-wrap: anywhere;

  strong {
    font: 400 var(--module-display) / 1 var(--serif);
    font-variant-numeric: tabular-nums;
    letter-spacing: -0.04em;
    color: var(--ink);
  }
}

.event {
  font-size: var(--module-text);
  color: var(--ink);
  text-wrap: balance;
}

.caption {
  font-size: var(--module-caption);
  color: var(--module-label);
}
</style>
