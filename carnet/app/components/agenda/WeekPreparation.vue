<script setup lang="ts">
import { ChevronDown, ClipboardCheck } from '@lucide/vue'
import type { PlannerItem } from '~/composables/useWorkspace'
import { dateKey, errorText, formatDate, hour, plusDays } from '~/utils/planner'

const props = defineProps<{ items: PlannerItem[], week: Date[], today: Date }>()
const { setPreparationDone, acknowledgeError } = useWorkspace()
const currentWeek = computed(() => props.week.some(day => dateKey(day) === dateKey(props.today)))
const period = ref<'tomorrow' | 'week'>(currentWeek.value ? 'tomorrow' : 'week')
const showDone = ref(false)
const saving = reactive(new Set<string>())
const error = ref('')
const list = useTemplateRef('list')
const disclosure = useTemplateRef('disclosure')
const weekStart = computed(() => dateKey(props.week[0]!))
watch(weekStart, () => {
  period.value = 'week'
})
watch([period, weekStart], () => {
  showDone.value = false
})
const dates = computed(() => period.value === 'tomorrow' ? [plusDays(props.today, 1)] : props.week)
const caption = computed(() => {
  const first = dates.value[0]!, last = dates.value.at(-1)!
  if (period.value === 'tomorrow') return formatDate(first, { weekday: 'long', day: 'numeric', month: 'long' })
  return 'Du ' + formatDate(first, { day: 'numeric', month: first.getMonth() === last.getMonth() ? undefined : 'long' })
    + ' au ' + formatDate(last, { day: 'numeric', month: 'long' })
})

// Each checklist belongs to the start of its event, including events spanning several days.
const preparations = computed(() => {
  const start = new Date(dates.value[0]!).setHours(0, 0, 0, 0)
  const end = plusDays(dates.value.at(-1)!, 1).setHours(0, 0, 0, 0)
  return props.items.flatMap(({ id, data }) => {
    if (!data.start || !data.todos?.length || data.sourceStatus === 'cancelled'
      || !['lesson', 'meeting', 'council'].includes(data.kind)) return []
    const time = Date.parse(data.start)
    if (time < start || time >= end) return []
    const day = dateKey(data.start)
    const context = [data.group || data.title, hour(data.start)].join(' · ')
    return data.todos.map(todo => ({ itemId: id, todo, time, day, context }))
  }).sort((a, b) => a.time - b.time)
})
const completed = computed(() => preparations.value.filter(row => row.todo.done).length)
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
  <section
    class="week-preparation"
    aria-labelledby="preparation-heading"
  >
    <header>
      <div class="preparation-heading">
        <span class="preparation-icon"><ClipboardCheck
          :size="21"
          :stroke-width="1.6"
          aria-hidden="true"
        /></span>
        <div>
          <h2 id="preparation-heading">
            À préparer
          </h2>
          <small class="period-caption">{{ caption }}</small>
        </div>
      </div>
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
          Demain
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
    </header>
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
        <h3 v-if="period === 'week'">
          <time :datetime="group.day">{{ formatDate(group.date, { weekday: 'long', day: 'numeric', month: 'long' }) }}</time>
        </h3>
        <ul>
          <li
            v-for="row in group.rows"
            :key="row.itemId + ':' + row.todo.id"
          >
            <label>
              <input
                type="checkbox"
                :checked="row.todo.done"
                :aria-disabled="saving.has(row.itemId)"
                @click="saving.has(row.itemId) && $event.preventDefault()"
                @change="check($event, row)"
              >
              <span
                class="task-label"
                :class="{ struck: row.todo.done }"
              >{{ row.todo.text }}</span>
              <small>{{ row.context }}</small>
            </label>
          </li>
        </ul>
      </div>
      <p
        v-if="!groups.length"
        class="preparation-empty"
        role="status"
      >
        {{ preparations.length ? 'Tout est prêt' : 'Rien à préparer' }}
        {{ period === 'tomorrow' ? 'pour demain.' : 'pour cette semaine.' }}
      </p>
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
  </section>
</template>

<style scoped lang="scss">
.week-preparation {
  container-type: inline-size;
  margin-block-start: 1rem;
  padding: clamp(1rem, 2vw, 1.4rem);
  border: 1px solid var(--line);
  border-radius: 12px;
  background: var(--page);

  header,
  .preparation-heading {
    display: flex;
    align-items: center;
    gap: .75rem;
  }

  header {
    justify-content: space-between;
    flex-wrap: wrap;
    margin-block-end: 1rem;
  }

  h2 {
    font-size: var(--card-title);
    letter-spacing: -.035em;
  }
}

.preparation-icon {
  display: grid;
  place-items: center;
  width: 2.4rem;
  height: 2.6rem;
  border-radius: 9px;
  background: var(--accent-tint);
  color: var(--roast);
}

.period-caption {
  display: block;
  margin-block-start: .2rem;
}

.period-caption::first-letter,
.preparation-day h3::first-letter {
  text-transform: uppercase;
}

.preparation-day {
  & + & {
    margin-block-start: 1rem;
  }

  h3 {
    margin-block-end: .25rem;
    color: var(--roast);
    font-size: .88rem;
  }

  ul {
    list-style: none;
    margin: 0;
    padding: 0;
  }

  label {
    grid-template: 'check context task' auto / auto minmax(6rem, 9rem) minmax(0, 1fr);
    align-items: baseline;
    gap: .12rem .65rem;
    padding: .5rem;
    border-radius: 6px;
    font-size: .95rem;
    font-weight: 500;
    cursor: pointer;
    overflow-wrap: anywhere;

    &:hover,
    &:focus-within {
      background: var(--panel-tint);
    }
  }

  input {
    grid-area: check;
    margin: 0;
    align-self: start;
    margin-block-start: .15rem;
  }

  small {
    grid-area: context;
  }

  .task-label {
    grid-area: task;
  }
}

.preparation-empty {
  color: var(--muted);
  font-size: .93rem;
}

.completed-toggle {
  margin-block-start: .75rem;
  font-size: .85rem;

  &[aria-expanded='true'] svg {
    transform: rotate(180deg);
  }
}

@container (max-width: 30rem) {
  .preparation-day label {
    grid-template:
      'check task' auto
      '. context' auto / auto minmax(0, 1fr);
  }
}
</style>
