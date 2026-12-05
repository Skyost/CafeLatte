<script setup lang="ts">
import { ChevronDown, ClipboardCheck } from '@lucide/vue'
import type { PlannerItem } from '~/composables/useWorkspace'
import { dateKey, errorText, formatDate, hour, plusDays, weekDays } from '~/utils/planner'

const props = defineProps<{ items: PlannerItem[], week: Date[], nextDay: Date, today: Date }>()
const { setPreparationDone, acknowledgeError } = useWorkspace()
const currentWeek = computed(() => dateKey(props.week[0]!) === dateKey(weekDays(props.today)[0]!))
const nextDayLabel = computed(() => dateKey(props.nextDay) === dateKey(plusDays(props.today, 1))
  ? 'Demain'
  : formatDate(props.nextDay, { weekday: 'long' }))
const period = ref<'tomorrow' | 'week'>(currentWeek.value ? 'tomorrow' : 'week')
const showDone = ref(false)
const saving = reactive(new Set<string>())
const error = ref('')
const list = useTemplateRef('list')
const disclosure = useTemplateRef('disclosure')
const weekStart = computed(() => dateKey(props.week[0]!))
watch(weekStart, () => {
  period.value = currentWeek.value ? 'tomorrow' : 'week'
})
watch([period, weekStart], () => {
  showDone.value = false
})
const dates = computed(() => period.value === 'tomorrow' ? [props.nextDay] : props.week)
const caption = computed(() => {
  const first = dates.value[0]!, last = dates.value.at(-1)!
  if (period.value === 'tomorrow') return formatDate(first, { weekday: 'long', day: 'numeric', month: 'long' })
  return 'Du ' + formatDate(first, { day: 'numeric', month: first.getMonth() === last.getMonth() ? undefined : 'long' })
    + ' au ' + formatDate(last, { day: 'numeric', month: 'long' })
})

// Each checklist belongs to the start of its event, including events spanning several days.
const preparations = computed(() => {
  const days = new Set(dates.value.map(day => dateKey(day)))
  return props.items.flatMap(({ id, data }) => {
    if (!data.start || !data.todos?.length || data.sourceStatus === 'cancelled'
      || !['lesson', 'meeting', 'council'].includes(data.kind)) return []
    const time = Date.parse(data.start)
    const day = dateKey(data.start)
    if (!days.has(day)) return []
    const context = [data.group || data.title, hour(data.start)].join(' · ')
    return data.todos.map(todo => ({ itemId: id, todo, time, day, context }))
  }).sort((a, b) => a.time - b.time)
})
const completed = computed(() => preparations.value.filter(row => row.todo.done).length)
const remaining = computed(() => preparations.value.length - completed.value)
const periodLabel = computed(() => period.value === 'tomorrow'
  ? nextDayLabel.value
  : currentWeek.value ? 'Cette semaine' : 'Semaine affichée')
const groups = computed(() => dates.value.map((date) => {
  const day = dateKey(date)
  return { day, date, rows: preparations.value.filter(row => row.day === day && (showDone.value || !row.todo.done)) }
}).filter(group => group.rows.length))

/** When a completed row disappears, keep keyboard users on the next available task. */
async function check(event: Event, row: typeof preparations.value[number]) {
  const input = event.currentTarget as HTMLInputElement
  const checkboxes = () => Array.from(list.value?.querySelectorAll('input') ?? [])
  const index = checkboxes().indexOf(input)
  saving.add(row.itemId)
  error.value = ''
  try {
    await setPreparationDone(row.itemId, row.todo.id, input.checked)
    await nextTick()
    if (!input.isConnected && document.activeElement === document.body) {
      const remaining = checkboxes()
      const target = remaining[Math.min(index, remaining.length - 1)] ?? disclosure.value
      target?.focus({ preventScroll: true })
    }
  }
  catch (issue) {
    const stored = props.items.find(item => item.id === row.itemId)?.data.todos?.find(todo => todo.id === row.todo.id)
    input.checked = stored?.done ?? false
    acknowledgeError(issue)
    error.value = errorText(issue)
  }
  finally {
    saving.delete(row.itemId)
  }
}
</script>

<template>
  <AgendaDisclosure
    class="week-preparation"
    title="À préparer"
    :icon="ClipboardCheck"
    preference="cafe-latte.agenda.preparation-expanded"
  >
    <template #label="{ open }">
      <span class="period-label">{{ open ? caption : periodLabel }}</span>
    </template>
    <template #summary>
      <span role="status">{{ remaining ? remaining + ' à faire' : completed ? 'Tout est prêt' : 'Rien à préparer' }}</span>
    </template>
    <div
      class="seg"
      role="group"
      aria-label="Période de préparation"
    >
      <button
        type="button"
        :class="{ selected: period === 'tomorrow' }"
        :aria-pressed="period === 'tomorrow'"
        @click="period = 'tomorrow'"
      >
        {{ nextDayLabel }}
      </button>
      <button
        type="button"
        :class="{ selected: period === 'week' }"
        :aria-pressed="period === 'week'"
        @click="period = 'week'"
      >
        {{ currentWeek ? 'Cette semaine' : 'Semaine affichée' }}
      </button>
    </div>
    <p
      v-if="error"
      role="alert"
      class="alert"
    >
      {{ error }}
    </p>
    <div ref="list">
      <div
        v-for="group in groups"
        :key="group.day"
        class="preparation-day"
      >
        <h4 v-if="period === 'week'">
          <time :datetime="group.day">{{ formatDate(group.date, { weekday: 'long', day: 'numeric', month: 'long' }) }}</time>
        </h4>
        <ul>
          <li
            v-for="row in group.rows"
            :key="row.itemId + ':' + row.todo.id"
          >
            <AgendaPreparationTask
              :todo="row.todo"
              :context="row.context"
              :busy="saving.has(row.itemId)"
              @change="check($event, row)"
            />
          </li>
        </ul>
      </div>
    </div>
    <button
      v-if="completed"
      ref="disclosure"
      type="button"
      class="text-button completed-toggle"
      :aria-expanded="showDone"
      @click="showDone = !showDone"
    >
      <ChevronDown
        :size="15"
        aria-hidden="true"
      />
      {{ showDone ? 'Masquer' : 'Afficher' }} les tâches terminées ({{ completed }})
    </button>
  </AgendaDisclosure>
</template>

<style scoped lang="scss">
.seg {
  display: flex;
  width: 100%;

  button {
    flex: 1;
    min-width: 0;
    padding-inline: .35rem;
    font-size: .8rem;

    &::first-letter {
      text-transform: uppercase;
    }
  }
}

.period-label {
  display: inline-block;
}

.period-label::first-letter,
.preparation-day h4::first-letter {
  text-transform: uppercase;
}

.preparation-day {
  margin-block-start: .45rem;

  & + & {
    margin-block-start: 1rem;
  }

  ul {
    list-style: none;
    margin: 0;
    padding: 0;
  }
}

.completed-toggle {
  margin-block-start: .75rem;
  font-size: .85rem;

  &[aria-expanded='true'] svg {
    transform: rotate(180deg);
  }
}
</style>
