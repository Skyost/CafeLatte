<script setup lang="ts">
import { BookOpen, ClipboardList, MapPin, Paperclip, Pencil, Plus, Send } from '@lucide/vue'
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
const { issue: readIssue, refresh: retryRead } = useUpcomingJournal(() => props.item)
const lessonTitle = computed(() => data.value.lessonTitle?.trim() || data.value.title)
const dayLabel = computed(() => dateKey(data.value.start!) === dateKey(props.today)
  ? 'Aujourd’hui'
  : formatDate(data.value.start!, { weekday: 'long', day: 'numeric', month: 'long' }))
const timeRange = computed(() => hour(data.value.start!) + (data.value.end ? ' – ' + hour(data.value.end) : ''))
const readOnly = computed(() => journalIsReadOnly(data.value.journalAccess))
const blocks = computed(() => blocksOf(data.value))
const content = computed(() => blocks.value.map(block => ({
  title: block.title.trim(),
  text: documentText(block.ops).trim()
})).filter(block => block.title || block.text))
const excerpt = computed(() => {
  const first = content.value[0]
  if (!first) return ''
  const lead = first.text.split('\n').slice(0, 4).join('\n').slice(0, 200).trimEnd()
  return lead.length < first.text.length ? lead + '…' : lead
})
const canExpand = computed(() => content.value.length > 1 || excerpt.value !== (content.value[0]?.text ?? ''))
const expanded = ref(false)
const expected = computed(() => homeworkForLesson(props.item, items.value))
const homework = computed(() => assignmentsOf(data.value))
const documents = computed(() => blocks.value.flatMap(block => block.attachments))
const busy = ref(false), error = ref('')

/** Change only the selected preparation on the saved lesson, preserving edits from other devices. */
async function checkTodo(done: boolean, id: string) {
  busy.value = true
  error.value = ''
  try {
    await setPreparationDone(props.item.id, id, done)
  }
  catch (issue) {
    acknowledgeError(issue)
    error.value = errorText(issue)
  }
  finally { busy.value = false }
}
</script>

<template>
  <AgendaDisclosure
    title="Prochaine séance"
    class="next-lesson"
    :icon="BookOpen"
    preference="cafe-latte.agenda.next-lesson-expanded"
  >
    <template #label>
      {{ lessonTitle }}
    </template>
    <template #summary>
      <span class="schedule">
        <span v-if="lessonTitle !== data.title">{{ data.title }} ·</span>
        <span v-if="data.group">{{ data.group }}</span>
        <span
          v-if="current"
          class="live"
        >En cours</span>
        <span v-else>{{ dayLabel }},</span>
        <time :datetime="data.start">{{ timeRange }}</time>
      </span>
    </template>
    <template #action>
      <Button
        type="button"
        variant="text"
        size="small"
        title="Modifier la séance"
        aria-label="Modifier la séance"
        @click="emit('edit')"
      >
        <template #icon>
          <Pencil
            :size="16"
            aria-hidden="true"
          />
        </template>
      </Button>
    </template>
    <div class="lesson-body">
      <div
        v-if="readIssue"
        role="status"
      >
        <p>{{ readIssue }}</p>
        <Button
          type="button"
          variant="link"
          @click="retryRead"
        >
          Relire le cahier
        </Button>
      </div>
      <div
        v-if="data.location || timetableNotice(data)"
        class="lesson-meta"
      >
        <span v-if="data.location"><MapPin :size="14" />{{ data.location }}</span>
        <small v-if="timetableNotice(data)">{{ timetableNotice(data) }}</small>
      </div>
      <div v-if="data.todos?.length">
        <h4>À prévoir</h4>
        <AgendaPreparationTask
          v-for="todo in data.todos"
          :key="todo.id"
          :todo="todo"
          :busy="busy"
          :save="done => checkTodo(done, todo.id)"
        />
        <LatteMessage
          v-if="error"
          severity="error"
        >
          {{ error }}
        </LatteMessage>
      </div>
      <div v-if="expected.length">
        <h4>Travail pour cette séance</h4>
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
      <div v-if="content.length">
        <h4>Contenu</h4>
        <div
          v-for="(block, index) in expanded ? content : content.slice(0, 1)"
          :key="index"
          class="lesson-block"
        >
          <strong v-if="block.title">{{ block.title }}</strong>
          <p v-if="block.text">
            {{ expanded ? block.text : excerpt }}
          </p>
        </div>
        <Button
          v-if="canExpand"
          type="button"
          variant="link"
          class="expand"
          :aria-expanded="expanded"
          @click="expanded = !expanded"
        >
          {{ expanded ? 'Réduire le contenu' : 'Lire la suite' }}
        </Button>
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
              <LessonFileLinks
                v-if="row.attachments?.length"
                :files="row.attachments"
                :item-id="item.id"
              />
            </li>
          </ul>
          <Button
            v-if="!readOnly"
            variant="outlined"
            class="add-homework"
            type="button"
            @click="emit('edit', true)"
          >
            <Plus :size="15" />Ajouter du travail
          </Button>
        </details>
      </div>
      <small v-if="readOnly">Cahier en lecture seule dans PRONOTE.</small>
      <Button
        v-else-if="mode === 'account' && data.schoolId"
        class="publish"
        type="button"
        @click="emit('publish')"
      >
        <Send :size="15" />Envoyer vers PRONOTE
      </Button>
    </div>
  </AgendaDisclosure>
</template>

<style scoped lang="scss">
.schedule, .lesson-meta, .lesson-meta span {
  display: flex;
  align-items: baseline;
  flex-wrap: wrap;
  gap: var(--space-1) var(--space-2);
}

.schedule time {
  white-space: nowrap;
}

.live {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  color: var(--roast);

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
  gap: var(--space-4);
}

.lesson-meta {
  color: var(--muted);
  font: var(--agenda-meta);

  span {
    align-items: center;
  }
}

.lesson-block + .lesson-block {
  margin-block-start: var(--space-2);
}

.lesson-block strong {
  display: block;
  color: var(--espresso);
  font-weight: var(--weight-semibold);
}

.lesson-block, .homework {
  margin: 0;
  white-space: pre-line;
}

.expand {
  margin-block-start: var(--space-1);
  font-size: var(--text-sm);
}

.lesson-details {
  details + details {
    border-block-start: 1px solid var(--line);
  }

  details:first-child > summary {
    padding-block-start: var(--space-1);
  }

  summary {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    padding-block: var(--space-3);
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
    margin-block-end: var(--space-3);
  }
}

.homework {
  display: grid;
  gap: var(--space-2);
  padding-inline-start: var(--space-4);

  small {
    display: block;
  }
}

.add-homework, .publish {
  font-size: var(--text-sm);
}

.homework + .add-homework {
  margin-block-start: var(--space-3);
}
</style>
