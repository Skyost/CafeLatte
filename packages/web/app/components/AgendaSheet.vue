<script setup lang="ts">
import { CalendarDays, CalendarPlus } from '@lucide/vue'

const props = defineProps<{
  /** Local day used to build the default heading. */
  day: Date
  /** A week supplies its own title and subtitle. Days use their date and event count. */
  title?: string
  /** Override the count line, for example with the year in a weekly view. */
  subtitle?: string
  /** Number of visible entries. Supplying zero also shows the empty-state slot. */
  count?: number
  /** Heading for the empty state when this view uses different wording. */
  emptyTitle?: string
  /** Local YYYY-MM-DD value when the calendar picker is available. */
  dateInput?: string
  /** Heading level for embedding the sheet inside a broader page or preview. */
  headingTag?: 'h2' | 'h3'
}>()
const emit = defineEmits<{ select: [Date] }>()
const dateFormat = new Intl.DateTimeFormat('fr-FR', { weekday: 'long', day: 'numeric', month: 'long' })
const eventCount = computed(() => props.count ? props.count + (props.count === 1 ? ' événement' : ' événements') : 'Aucun événement')
function selectDate(event: Event) {
  const value = (event.target as HTMLInputElement).value
  if (value) emit('select', new Date(value + 'T12:00'))
}
</script>

<template>
  <section class="day-sheet">
    <div class="sheet-title">
      <component
        :is="dateInput ? 'label' : 'span'"
        class="folio-date"
        :title="dateInput ? 'Aller à une date' : undefined"
      >
        <CalendarDays :size="19" />
        <input
          v-if="dateInput"
          type="date"
          aria-label="Aller à une date"
          :value="dateInput"
          @change="selectDate"
          @click="($event.target as HTMLInputElement).showPicker?.()"
        >
      </component>
      <div>
        <component
          :is="headingTag || 'h2'"
          class="sheet-heading"
        >
          {{ title || dateFormat.format(day) }}
        </component>
        <small>{{ subtitle ?? eventCount }}</small>
      </div>
      <slot name="actions" />
    </div>
    <slot name="notice" />
    <div
      v-if="count === 0"
      class="day-empty"
    >
      <span class="empty-fold"><CalendarPlus
        :size="27"
        :stroke-width="1.4"
      /></span>
      <h3>{{ emptyTitle || 'La journée est libre' }}</h3>
      <slot name="empty" />
    </div>
    <slot v-else />
  </section>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.day-sheet {
  border: 1px solid var(--line);
  border-radius: var(--radius-lg);
  background: var(--page);
}

.folio-date,
.empty-fold {
  display: inline-grid;
  place-items: center;
  border-radius: var(--radius-lg);
  color: var(--espresso);
}

.sheet-heading::first-letter {
  text-transform: uppercase;
}

.sheet-title {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  padding: var(--space-5) var(--space-6);
  border-bottom: 1px solid var(--line);

  .sheet-heading {
    margin: 0;
    font-family: var(--serif);
    font-weight: var(--weight-regular);
    font-size: var(--card-title);
    letter-spacing: -0.035em;
  }

  small {
    display: block;
    margin-top: var(--space-1);
  }
}

.folio-date {
  width: 38px;
  height: 42px;
  border: 1px solid var(--line);
  background: var(--panel-tint);
  flex: none;
  position: relative;

  input[type='date'] {
    position: absolute;
    inset: 0;
    width: 100%;
    height: 100%;
    min-height: 0;
    opacity: 0;
    cursor: pointer;
  }

  &:focus-within {
    outline: var(--focus-ring);
    outline-offset: var(--focus-offset);
  }
}

.day-empty {
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
  padding: clamp(32px, 5vw, 70px) 16px;
  gap: var(--space-3);
}

.empty-fold {
  width: 58px;
  height: 58px;
  color: var(--muted);
  background: var(--panel-tint);
  transform: rotate(-4deg);
  border: 1px solid var(--latte);
  margin-bottom: var(--space-1);
  border-radius: var(--radius-lg) var(--radius-lg) var(--radius-lg) 2px;
}

.day-empty h3 {
  font: 400 1.65rem var(--serif);
  letter-spacing: -0.035em;
}

.day-empty :slotted(p) {
  color: var(--muted);
  font-size: var(--text-control);
  max-width: 40ch;
}

.day-empty :slotted(.button) {
  margin-top: var(--space-2);
}

@media (width <= #{$compact}) {
  .sheet-title {
    padding: var(--space-4);
  }
}

@media (width <= #{$sm}) {
  .day-empty {
    padding: var(--space-8) var(--space-4);
  }
}
</style>
