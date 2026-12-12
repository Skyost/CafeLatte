<script setup lang="ts">
import { Repeat } from '@lucide/vue'
import type { ItemData } from '#shared/planner'
import { holidayAt } from '#shared/school-holidays'
import { repeatedEntries } from '~/utils/repeat'
import { formatDate } from '~/utils/planner'

const props = defineProps<{
  /** Kind of the first occurrence, copied to the next ones. */
  kind: ItemData['kind']
  /** Title copied to every occurrence. */
  title: string
  /** Local start of the first occurrence, as typed in the form. */
  start: string
  /** Local end of the first occurrence, as typed in the form. */
  end: string
}>()
// Keep the settings together in the parent draft, including when a draft is restored.
const every = defineModel<number>('every', { required: true })
const until = defineModel<string>('until', { required: true })
const avoidHolidays = defineModel<boolean>('avoidHolidays', { required: true })
const { zone, zones, holidays, status } = useSchoolHolidays()
const base = computed(() => every.value && props.start && props.end
  ? { kind: props.kind, title: props.title, start: props.start, end: props.end }
  : undefined)
const allRepeats = computed(() => base.value ? repeatedEntries(base.value, every.value, until.value) : [])
// Occurrences after the first one that fall during the selected zone's holidays.
const clashes = computed(() => allRepeats.value.flatMap((entry) => {
  const holiday = holidayAt(entry.start!, holidays.value)
  return holiday ? [holiday.name] : []
}))
const clashNames = computed(() => [...new Set(clashes.value)].join(', '))
const repeats = computed(() => base.value && avoidHolidays.value && clashes.value.length
  ? repeatedEntries(base.value, every.value, until.value, date => !!holidayAt(date, holidays.value))
  : allRepeats.value)
defineExpose({
  /** Occurrences to create after the first one. */
  repeats,
  loading: computed(() => every.value > 0 && avoidHolidays.value && status.value === 'loading'),
  /** Whether a repetition is asked for but its end leaves no other occurrence. */
  incomplete: computed(() => every.value > 0 && !repeats.value.length)
})
</script>

<template>
  <div class="repeat-row">
    <LatteSelect
      v-model="every"
      label="Répétition"
      :options="[
        { label: 'Une seule fois', value: 0 },
        { label: 'Chaque semaine', value: 1 },
        { label: 'Une semaine sur deux', value: 2 },
      ]"
    >
      <template #label>
        <span class="label-with-icon"><Repeat
          :size="15"
          aria-hidden="true"
        />Répétition</span>
      </template>
    </LatteSelect>
    <label v-if="every">Jusqu’au<InputText
      v-model="until"
      type="date"
      required
      :min="start.slice(0, 10)"
    /></label>
    <LatteSelect
      v-if="every"
      v-model="zone"
      label="Vacances scolaires"
      :options="[{ label: 'Ne pas en tenir compte', value: '' }, ...zones.map(name => ({ label: name, value: name }))]"
    />
    <label
      v-if="every && clashes.length"
      class="check-label avoid-holidays"
    ><Checkbox
      v-model="avoidHolidays"
      binary
    /> Ne pas créer {{ clashes.length > 1 ? 'les ' + clashes.length : 'celui' }} qui {{ clashes.length > 1 ? 'tombent' : 'tombe' }} pendant les vacances</label>
    <p
      v-if="every"
      class="repeat-summary"
      :class="{ warning: clashes.length && !avoidHolidays }"
      role="status"
    >
      <template v-if="repeats.length">
        {{ repeats.length + 1 }} {{ kind === 'lesson' ? 'cours' : 'événements' }}, jusqu’au {{ formatDate(repeats.at(-1)!.start!, { weekday: 'long', day: 'numeric', month: 'long' }) }}.
        <template v-if="clashes.length && avoidHolidays">
          {{ clashes.length }} {{ clashes.length > 1 ? 'semaines de vacances sont sautées' : 'semaine de vacances est sautée' }} : {{ clashNames }}.
        </template>
        <template v-else-if="clashes.length">
          Attention, {{ clashes.length }} {{ clashes.length > 1 ? 'tombent' : 'tombe' }} pendant les vacances : {{ clashNames }}.
        </template>
        <template v-else-if="status === 'loading'">
          Lecture du calendrier des vacances…
        </template>
        <template v-else-if="status === 'error'">
          Le calendrier des vacances est indisponible. Vérifiez les semaines de vacances après l’ajout.
        </template>
        <template v-else-if="!zone">
          Indiquez votre zone pour sauter les semaines de vacances scolaires.
        </template>
        <template v-else>
          Aucune séance ne tombe pendant les vacances.
        </template>
        Le contenu reste propre à chaque séance.
      </template>
      <template v-else>
        Choisissez une date après le premier {{ kind === 'lesson' ? 'cours' : 'événement' }}.
      </template>
    </p>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.repeat-row {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--space-3);

  @media (width <= #{$sm}) {
    grid-template-columns: 1fr;
  }
}

.label-with-icon {
  display: inline-flex;
  align-items: center;
  gap: var(--space-2);
}

.avoid-holidays {
  align-self: end;
  min-height: 42px;
}

.repeat-summary {
  grid-column: 1 / -1;
  margin: 0;
  padding: var(--space-3);
  border-radius: var(--radius-md);
  background: var(--panel-tint);
  border: 1px solid var(--line);
  color: var(--muted);
  font-size: var(--text-md);
  line-height: 1.5;

  &.warning {
    color: var(--crema);
    background: var(--accent-tint);
    border-color: var(--latte);
  }
}
</style>
