<script setup lang="ts">
import { ClipboardCheck, ClipboardList, FolderOpen, Paperclip } from '@lucide/vue'
import { assignmentsOf, type Assignment } from '#shared/assignments'
import { assignmentDue, blocksOf } from '#shared/journal-blocks'
import { documentHtml, documentText, validDocument } from '#shared/lesson-document'
import { timetableTitle } from '#shared/planner'
import type { PlannerItem } from '~/composables/useWorkspace'
import { homeworkForLesson } from '~/utils/lesson-homework'
import { hour } from '~/utils/planner'

const props = defineProps<{ lesson?: { item: PlannerItem, current: boolean }, projected?: boolean }>()
const emit = defineEmits<{ open: [PlannerItem] }>()
const { items } = useWorkspace()
const item = computed(() => props.lesson?.item)
const data = computed(() => item.value?.data)
const timeRange = computed(() => {
  if (!data.value?.start) {
    return ''
  }
  return hour(data.value.start) + (data.value.end ? ' – ' + hour(data.value.end) : '')
})
const heading = computed(() => data.value?.lessonTitle?.trim())
const subject = computed(() => data.value ? timetableTitle(data.value) : '')

// The primary title is already in the header. Only serialize validated operations, never provider HTML.
const content = computed(() => data.value
  ? blocksOf({ ...data.value, lessonTitle: '' }).map(({ title, ops }) => ({
      title: title.trim(),
      html: validDocument(ops) && documentText(ops).trim() ? documentHtml(ops) : ''
    })).filter(block => block.title || block.html)
  : [])

/** A document can be the entire instruction, even when the text field is empty. */
function hasWork(row: Assignment) {
  return Boolean(row.text.trim() || row.attachments?.length)
}

const homework = computed(() => {
  if (!item.value) {
    return []
  }
  const expected: Assignment[] = homeworkForLesson(item.value, items.value).filter(hasWork)
  const given = assignmentsOf(item.value.data).filter(hasWork)
  return [
    { label: 'Travail pour cette séance', icon: ClipboardCheck, rows: expected },
    { label: 'Travail à faire', icon: ClipboardList, rows: given }
  ].filter(section => section.rows.length)
})
</script>

<template>
  <div
    v-if="!data"
    class="lesson empty"
  >
    <p>Aucune autre séance aujourd’hui.</p>
    <small v-if="!projected">Le module affiche la séance en cours, ou la suivante de la journée.</small>
  </div>
  <article
    v-else
    :key="item?.id"
    class="lesson"
  >
    <LatteMetadata
      class="when"
      :items="{ time: timeRange, group: data.group }"
    >
      <span>{{ lesson?.current ? 'En cours' : 'Ensuite' }}</span>
    </LatteMetadata>
    <strong class="lesson-title">{{ heading || subject }}</strong>
    <span
      v-if="heading && subject"
      class="when"
    >{{ subject }}</span>
    <div
      v-for="(block, index) in content"
      :key="index"
      class="content"
    >
      <strong v-if="block.title">{{ block.title }}</strong>
      <div
        v-if="block.html"
        v-html="block.html"
      />
    </div>
    <div
      v-if="homework.length"
      class="homework"
    >
      <details
        v-for="section in homework"
        :key="section.label"
      >
        <summary>
          <component
            :is="section.icon"
            size="1.1em"
            aria-hidden="true"
          />
          {{ section.label }}
          <span class="count">{{ section.rows.length }}</span>
        </summary>
        <ul>
          <li
            v-for="(row, index) in section.rows"
            :key="index"
          >
            <small v-if="row.due">Pour le {{ assignmentDue(row.due) }}</small>
            <span v-if="row.text.trim()">{{ row.text.trim() }}</span>
            <small
              v-for="(file, fileIndex) in row.attachments"
              :key="fileIndex"
            >
              <Paperclip
                size="1em"
                aria-hidden="true"
              />{{ file.label }}
            </small>
          </li>
        </ul>
      </details>
    </div>
    <Button
      v-if="item"
      variant="outlined"
      class="open-lesson"
      type="button"
      @click="emit('open', item)"
    >
      <FolderOpen
        size="1em"
        aria-hidden="true"
      />Ouvrir
    </Button>
  </article>
</template>

<style scoped lang="scss">
.lesson {
  --lesson-caption: min(var(--module-caption), .9em);

  display: grid;
  justify-items: center;
  gap: .35em;
  width: min(96%, 46ch);
  color: var(--ink);
  font-size: min(var(--module-text), max(1rem, min(4.5cqw, 3.4cqh)));
  line-height: 1.35;
  overflow-wrap: anywhere;

  &.empty p {
    color: var(--module-label);
  }

  small {
    font-size: var(--lesson-caption);
    color: var(--module-label);
  }
}

.lesson-title {
  font: 700 1.45em / 1.1 var(--display);
  text-wrap: balance;
}

.open-lesson {
  min-height: 2rem;
  margin-top: .25em;
  padding: .25em .75em;
  font-size: var(--lesson-caption);
}

.when {
  justify-content: center;
  font-size: var(--lesson-caption);
  color: var(--module-label);
}

.content {
  width: 100%;
  margin-top: .25em;
  white-space: pre-wrap;
  text-wrap: pretty;

  :deep(:is(ul, ol)) {
    width: fit-content;
    margin: .25em auto;
    padding-inline-start: 1.25em;
    text-align: start;
  }

  :deep(:is(h1, h2, h3)) {
    font: 700 1.15em / 1.25 var(--sans);
    letter-spacing: normal;
  }
}

.homework {
  justify-self: stretch;
  margin-top: .35em;
  border-radius: var(--radius-md);
  background: color-mix(in srgb, var(--page) 70%, transparent);
  text-align: start;

  details + details {
    border-top: 1px solid var(--line);
  }

  summary {
    display: flex;
    align-items: center;
    gap: .55em;
    min-height: 2.5rem;
    padding: .6em .8em;
    border-radius: var(--radius-md);
    color: var(--module-label);
    font-size: var(--lesson-caption);
    font-weight: 600;
    cursor: pointer;

    &::after {
      flex-shrink: 0;
      margin-inline-start: .2em;
    }

    &:hover {
      background: color-mix(in srgb, currentcolor 5%, transparent);
    }
  }

  svg {
    flex-shrink: 0;
  }

  .count {
    min-width: 1.65em;
    margin-inline-start: auto;
    padding: .1em .3em;
    border-radius: var(--radius-sm);
    background: color-mix(in srgb, currentcolor 8%, transparent);
    font-size: .85em;
    text-align: center;
  }

  ul {
    display: grid;
    gap: .5em;
    padding: 0 .8em .65em;
    margin: 0;
    list-style: none;
  }

  li {
    display: grid;
    gap: .1em;
    white-space: pre-line;

    & + li {
      padding-top: .5em;
      border-top: 1px solid var(--line);
    }
  }

  small {
    display: flex;
    align-items: center;
    gap: .35em;
    font-weight: 500;
  }
}

@container (max-height: 16rem) {
  .lesson {
    gap: .15em;
  }

  .lesson-title + .when {
    display: none;
  }
}
</style>
