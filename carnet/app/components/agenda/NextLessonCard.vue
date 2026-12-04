<script setup lang="ts">
import { ArrowUpRight, BookOpen, ClipboardList, MapPin, Paperclip, Plus, Send } from '@lucide/vue'
import { assignmentsOf } from '#shared/assignments'
import { assignmentDue, blocksOf } from '#shared/journal-blocks'
import { documentText } from '#shared/lesson-document'
import { timetableNotice, type PlannerItem } from '#shared/planner'
import { journalIsReadOnly } from '#shared/teacher-journal'
import { homeworkForLesson } from '~/utils/lesson-homework'
import { dateKey, errorText, formatDate, hour } from '~/utils/planner'

const props = defineProps<{ item: PlannerItem, current: boolean, today: Date }>()
const emit = defineEmits<{ edit: [addHomework?: boolean], publish: [] }>()
const { mode, items, setPreparationDone, acknowledgeError } = useWorkspace()
const data = computed(() => props.item.data)
const when = computed(() => {
  const start = data.value.start!
  const date = dateKey(start) === dateKey(props.today) ? 'Aujourd’hui' : formatDate(start, { weekday: 'long', day: 'numeric', month: 'long' })
  const time = hour(start) + (data.value.end ? ' – ' + hour(data.value.end) : '')
  return props.current ? time : date + ' · ' + time
})
const readOnly = computed(() => journalIsReadOnly(data.value.journalAccess))
const blocks = computed(() => blocksOf(data.value))
const content = computed(() => blocks.value.map(block => [block.title, documentText(block.ops)].filter(Boolean).join('\n')).filter(Boolean).join('\n\n'))
const excerpt = computed(() => {
  const text = content.value.trim()
  const lead = text.split('\n').slice(0, 4).join('\n').slice(0, 200).trimEnd()
  return lead.length < text.length ? lead + '…' : text
})
const expanded = ref(false)
const expected = computed(() => homeworkForLesson(props.item, items.value))
const homework = computed(() => assignmentsOf(data.value))
const documents = computed(() => [
  ...blocks.value.flatMap(block => block.attachments),
  ...homework.value.flatMap(row => row.attachments || [])
])
const busy = ref(false), error = ref('')

/** Change only the selected preparation on the saved lesson, preserving edits from other devices. */
async function checkTodo(event: Event, id: string) {
  const input = event.currentTarget as HTMLInputElement
  busy.value = true
  error.value = ''
  try {
    await setPreparationDone(props.item.id, id, input.checked)
  }
  catch (issue) {
    input.checked = data.value.todos?.find(todo => todo.id === id)?.done ?? false
    acknowledgeError(issue)
    error.value = errorText(issue)
  }
  finally { busy.value = false }
}
</script>

<template>
  <section
    class="next-lesson"
    aria-labelledby="next-lesson-heading"
  >
    <header>
      <h3 id="next-lesson-heading">
        <BookOpen :size="19" />Prochaine séance
      </h3>
      <button
        type="button"
        class="icon-button small"
        aria-label="Ouvrir la fiche de la séance"
        title="Ouvrir la fiche de la séance"
        @click="emit('edit')"
      >
        <ArrowUpRight :size="18" />
      </button>
    </header>

    <details class="lesson-disclosure">
      <summary class="lesson-identity">
        <span class="subject">
          <strong>{{ data.title }}</strong>
          <span
            v-if="data.group"
            class="group"
          >{{ data.group }}</span>
        </span>
        <span class="schedule">
          <span
            v-if="current"
            class="live"
          >En cours</span>
          <time :datetime="data.start">{{ when }}</time>
        </span>
      </summary>

      <div class="lesson-body">
        <div
          v-if="data.location || timetableNotice(data)"
          class="lesson-meta"
        >
          <span v-if="data.location"><MapPin :size="14" />{{ data.location }}</span>
          <small v-if="timetableNotice(data)">{{ timetableNotice(data) }}</small>
        </div>

        <div
          v-if="data.todos?.length"
          class="preparation"
        >
          <h5>À prévoir</h5>
          <label
            v-for="todo in data.todos"
            :key="todo.id"
          >
            <input
              type="checkbox"
              :checked="todo.done"
              :aria-disabled="busy"
              @click="busy && $event.preventDefault()"
              @change="checkTodo($event, todo.id)"
            ><span :class="{ struck: todo.done }">{{ todo.text }}</span>
          </label>
          <p
            v-if="error"
            role="alert"
            class="alert"
          >
            {{ error }}
          </p>
        </div>

        <div v-if="expected.length">
          <h5>Travail pour cette séance</h5>
          <ul class="homework">
            <li
              v-for="(row, index) in expected"
              :key="index"
            >
              {{ row.text }}
              <LessonFileLinks
                v-if="row.attachments.length"
                :files="row.attachments"
                :item-id="row.itemId"
              />
            </li>
          </ul>
        </div>

        <div v-if="content.trim()">
          <h5>Contenu</h5>
          <p class="lesson-text">
            {{ expanded ? content.trim() : excerpt }}
          </p>
          <button
            v-if="excerpt !== content.trim()"
            type="button"
            class="text-button expand"
            :aria-expanded="expanded"
            @click="expanded = !expanded"
          >
            {{ expanded ? 'Réduire le contenu' : 'Lire la suite' }}
          </button>
        </div>
        <div
          v-if="documents.length || homework.length || !readOnly"
          class="lesson-details"
        >
          <details v-if="documents.length">
            <summary><Paperclip :size="15" />Documents et liens <span>{{ documents.length }}</span></summary>
            <LessonFileLinks
              :files="documents"
              :item-id="item.id"
            />
          </details>
          <details v-if="homework.length || !readOnly">
            <summary><ClipboardList :size="15" />Travail donné <span>{{ homework.length }}</span></summary>
            <ul
              v-if="homework.length"
              class="homework"
            >
              <li
                v-for="(row, index) in homework"
                :key="row.id || index"
              >
                {{ row.text }}
                <small v-if="row.due">Pour le {{ assignmentDue(row.due) }}</small>
              </li>
            </ul>
            <button
              v-if="!readOnly"
              class="button add-homework"
              type="button"
              @click="emit('edit', true)"
            >
              <Plus :size="15" />Ajouter du travail
            </button>
          </details>
        </div>

        <small v-if="readOnly">Cahier en lecture seule dans PRONOTE.</small>
        <button
          v-else-if="mode === 'account' && data.schoolId"
          class="button primary publish"
          type="button"
          @click="emit('publish')"
        >
          <Send :size="15" />Envoyer vers PRONOTE
        </button>
      </div>
    </details>
  </section>
</template>

<style scoped lang="scss">
.next-lesson {
  display: grid;
  gap: .65rem;
  padding: clamp(.85rem, 1.3vw, 1.1rem);
  border: 1px solid var(--line);
  border-radius: 12px;
  background: var(--page);
  overflow-wrap: anywhere;

  header, h3, .lesson-details summary {
    display: flex;
    align-items: center;
    gap: .45rem;
  }

  header {
    justify-content: space-between;
  }

  h3 {
    font: 400 var(--card-title) / 1.1 var(--serif);
    letter-spacing: -.025em;
  }

  h5 {
    margin: 0 0 .4rem;
    color: var(--roast);
    font: 650 .85rem var(--sans);
  }

  svg {
    flex: none;
  }

  small {
    color: var(--muted);
  }
}

.lesson-identity {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  align-items: center;
  gap: .25rem .5rem;
  padding: .65rem .75rem;
  border-inline-start: 3px solid var(--latte);
  border-radius: 6px;
  background: var(--panel-tint);
  cursor: pointer;

  &:hover {
    background: var(--foam);
  }

  &::after {
    grid-area: 1 / 2 / span 2;
    margin-inline: .1rem;
    color: var(--roast);
  }
}

.subject, .schedule, .lesson-meta, .lesson-meta span {
  display: flex;
  align-items: baseline;
  flex-wrap: wrap;
  gap: .2rem .5rem;
}

.subject strong {
  font: 550 1.05rem / 1.2 var(--display);
}

.group {
  color: var(--roast);
  font-size: .85rem;
  font-weight: 600;
}

.schedule, .lesson-meta {
  color: var(--muted);
  font-size: .8rem;
}

.schedule {
  grid-column: 1;
}

.live {
  display: inline-flex;
  align-items: center;
  gap: .3rem;
  color: var(--roast);
  font-weight: 650;

  &::before {
    content: '';
    width: .4rem;
    height: .4rem;
    border-radius: 50%;
    background: currentcolor;
  }
}

.lesson-body {
  display: grid;
  gap: 1rem;
  padding-block-start: .85rem;
}

.lesson-meta span {
  align-items: center;
}

.preparation {
  label {
    display: flex;
    align-items: baseline;
    gap: .5rem;
    padding-block: .2rem;
    font-size: .88rem;
    font-weight: 450;
    cursor: pointer;
  }

  input {
    flex: none;
    margin: 0;
    accent-color: var(--roast);
  }
}

.lesson-text, .homework {
  margin: 0;
  white-space: pre-line;
  font-size: .88rem;
  line-height: 1.5;
}

.expand {
  margin-block-start: .2rem;
  font-size: .8rem;
}

.lesson-details {
  border-block-start: 1px solid var(--line);

  details {
    border-block-end: 1px solid var(--line);
  }

  summary {
    padding-block: .65rem;
    font-size: .82rem;
    font-weight: 600;
    cursor: pointer;

    span {
      margin-inline-start: auto;
      color: var(--muted);
      font-variant-numeric: tabular-nums;
    }

    &::after {
      flex: none;
      margin-inline: .1rem;
    }
  }

  details[open] > :last-child {
    margin-block-end: .65rem;
  }
}

.homework {
  display: grid;
  gap: .4rem;
  padding-inline-start: 1.1rem;

  small {
    display: block;
  }
}

.add-homework, .publish {
  font-size: .82rem;
}

.homework + .add-homework {
  margin-block-start: .65rem;
}
</style>
