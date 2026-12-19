<script setup lang="ts">
import { BookOpen, ChevronDown, GitCompareArrows, Pencil, RefreshCw, RotateCcw } from '@lucide/vue'
import type { JournalComparison } from '#shared/journal'
import { type PlannerItem, timetableTitle } from '#shared/planner'
import { isJournalBusy } from '~/utils/api-response'
import { errorText, formatDate, hour } from '~/utils/planner'

defineEmits<{ open: [item: PlannerItem] }>()
const { items, journalState, conflicts, accountRequest, verifyJournal, resolveConflict, resolveAllConflicts, acknowledgeError } = useWorkspace()
const { ask } = useAsk()
const message = ref(''), failed = ref(false), working = ref(false)
const selected = ref(''), comparison = shallowRef<JournalComparison>(), readError = ref('')
const hasConflict = computed(() => comparison.value?.sections.some(section => section.conflict))
const hasDraft = computed(() => comparison.value?.sections.some(section => !section.conflict))
const feedbackItem = ref('')
const resolvingAll = ref(false)
const canResolveAll = computed(() => conflicts.value.length > 1 && journalState.value?.conflictsVersion)
const progress = computed(() => {
  if (!working.value) {
    return ''
  }
  if (resolvingAll.value) {
    return 'Mise à jour des séances…'
  }
  return feedbackItem.value ? 'Mise à jour de la séance…' : 'Actualisation du cahier…'
})
const reading = ref(false)
const rows = computed(() => {
  const pending = journalState.value?.pendingItems || []
  const disputed = new Set(conflicts.value.map(c => c.itemId))
  const lessons = new Map(items.value.map(item => [item.id, item]))
  return Array.from(new Set([...disputed, ...pending]), id => ({ id, item: lessons.get(id), conflict: disputed.has(id) }))
    .sort((a, b) => Number(b.conflict) - Number(a.conflict) || (a.item?.data.start || '').localeCompare(b.item?.data.start || ''))
})
watch(rows, (current) => {
  if (!current.some(row => row.id === selected.value)) {
    selected.value = ''
  }
})
watch([selected, journalState], async ([id], _, onCleanup) => {
  let current = true
  onCleanup(() => {
    current = false
  })
  reading.value = Boolean(id)
  readError.value = ''
  if (id !== comparison.value?.itemId) {
    comparison.value = undefined
  }
  if (!id) {
    return
  }
  try {
    const result = await accountRequest<JournalComparison>('integrations/journal/comparison/' + encodeURIComponent(id))
    if (current) {
      comparison.value = result
    }
  }
  catch (error) {
    if (current) {
      comparison.value = undefined
      readError.value = errorText(error)
    }
  }
  finally {
    if (current) {
      reading.value = false
    }
  }
})
async function run<T>(action: () => Promise<T>, feedback: (result: T) => string, itemId = '') {
  failed.value = false
  working.value = true
  message.value = ''
  feedbackItem.value = itemId
  try {
    message.value = feedback(await action())
  }
  catch (error) {
    acknowledgeError(error)
    failed.value = !isJournalBusy(error)
    message.value = errorText(error)
  }
  finally {
    working.value = false
  }
}
function keep(choice: 'local' | 'remote') {
  const shown = comparison.value
  if (shown) {
    void run(() => resolveConflict(shown, choice), () => choice === 'remote'
      ? 'Version PRONOTE conservée dans le carnet.'
      : 'Version Café Latte conservée dans le carnet.', shown.itemId)
  }
}

/** Capture the count and version together, before the confirmation dialog opens. */
async function keepAll(choice: 'local' | 'remote') {
  const version = journalState.value?.conflictsVersion
  const count = conflicts.value.length
  if (!version || count < 2 || working.value) {
    return
  }
  const remote = choice === 'remote'
  const source = remote ? 'PRONOTE' : 'Café Latte'
  if (await ask({
    title: `Garder ${source} pour les ${count} séances ?`,
    message: (remote
      ? 'Dans les rubriques à départager, la dernière version lue dans PRONOTE remplacera vos modifications locales, y compris les documents et les liens.'
      : 'Dans les rubriques à départager, vos modifications resteront dans le carnet. Vous pourrez les envoyer plus tard.')
    + '\n\nLes autres rubriques resteront intactes. Rien ne sera envoyé à PRONOTE.',
    confirm: 'Garder ' + source,
    danger: remote,
    focusCancel: true
  })) {
    resolvingAll.value = true
    try {
      await run(() => resolveAllConflicts(version, choice), () => `Version ${source} conservée pour ${count} séances.`)
    }
    finally {
      resolvingAll.value = false
    }
  }
}

/** Keep the reviewed revision through confirmation so the server can reject any intervening edit. */
async function restore(item?: PlannerItem) {
  const shown = comparison.value
  if (!shown || working.value || reading.value) {
    return
  }
  const start = item?.data.start
  const lesson = [
    item && timetableTitle(item.data) + (item.data.group ? ' (' + item.data.group + ')' : ''),
    start && formatDate(start, { dateStyle: 'long', timeStyle: 'short' })
  ].filter(Boolean).join('\n')
  const sections = shown.sections.map(section => section.field === 'content' ? 'le contenu de la séance' : 'le travail à faire')
  if (await ask({
    title: 'Rétablir la version PRONOTE ?',
    message: (lesson ? lesson + '\n\n' : '')
      + 'La dernière version lue dans PRONOTE remplacera ' + sections.join(' et ') + ' dans votre carnet. '
      + 'Vos modifications locales seront perdues, y compris les changements de documents et de liens. Rien ne sera envoyé à PRONOTE.',
    confirm: 'Rétablir',
    danger: true,
    focusCancel: true
  })) {
    await run(() => resolveConflict(shown, 'restore'), () => 'Version PRONOTE rétablie dans le carnet.', shown.itemId)
  }
}
const listId = useId()
</script>

<template>
  <section class="connection-card">
    <header class="connection-title">
      <BookOpen
        :size="20"
        aria-hidden="true"
      />
      <h2>Mon espace professeur</h2>
    </header>
    <TeacherConnection />
  </section>
  <section
    v-if="rows.length || message || working"
    class="connection-card journal-review"
  >
    <header>
      <div class="review-heading">
        <div class="connection-title">
          <GitCompareArrows
            :size="20"
            aria-hidden="true"
          />
          <h2>Cahier de textes</h2>
        </div>
        <Button
          type="button"
          variant="link"
          :disabled="working"
          :aria-busy="working && !feedbackItem && !resolvingAll"
          @click="run(verifyJournal, notice => notice || (rows.length ? 'Les différences à examiner figurent ci-dessous.' : 'Votre cahier est à jour avec PRONOTE.'))"
        >
          <RefreshCw :size="15" />Actualiser le cahier
        </Button>
      </div>
      <p
        v-if="rows.length && !canResolveAll"
        class="journal-intro"
      >
        Comparez vos modifications à la dernière version lue dans PRONOTE.
      </p>
    </header>
    <ActionFeedback
      v-if="!feedbackItem || feedbackItem !== selected"
      :message="message"
      :progress="progress"
      :failed="failed"
    />
    <div
      v-if="canResolveAll"
      class="review-bulk"
      role="group"
      :aria-labelledby="listId"
    >
      <strong :id="listId">{{ conflicts.length }} séances à départager</strong>
      <div class="bulk-actions">
        <Button
          type="button"
          variant="outlined"
          :disabled="working"
          @click="keepAll('local')"
        >
          Garder Café Latte pour tous
        </Button>
        <Button
          type="button"
          variant="outlined"
          :disabled="working"
          @click="keepAll('remote')"
        >
          Garder PRONOTE pour tous
        </Button>
      </div>
    </div>
    <div
      v-if="rows.length"
      class="review-list"
    >
      <article
        v-for="row in rows"
        :key="row.id"
        class="lesson-review"
      >
        <button
          type="button"
          class="review-toggle"
          :aria-expanded="selected === row.id"
          :aria-controls="listId + row.id"
          @click="selected = selected === row.id ? '' : row.id"
        >
          <time
            v-if="row.item?.data.start"
            :datetime="row.item.data.start"
          >
            <strong>{{ formatDate(row.item.data.start, { day: '2-digit' }) }}</strong>
            <small>{{ formatDate(row.item.data.start, { month: 'short' }) }}</small>
          </time>
          <span class="lesson-name">
            <strong>{{ row.item ? timetableTitle(row.item.data) : 'Séance' }}</strong>
            <small v-if="row.item?.data.group || row.item?.data.start">
              <LatteMetadata :items="{ group: row.item.data.group, time: row.item.data.start && hour(row.item.data.start) }" />
            </small>
          </span>
          <span
            class="review-state"
            :class="{ disputed: row.conflict }"
          >{{ row.conflict ? 'À départager' : 'Modification locale' }}</span>
          <ChevronDown
            :size="17"
            aria-hidden="true"
          />
        </button>
        <div
          v-show="selected === row.id"
          :id="listId + row.id"
          class="review-body"
        >
          <template v-if="selected === row.id">
            <ActionFeedback
              :message="readError"
              failed
            />
            <p
              v-if="reading && !comparison"
              role="status"
            >
              Lecture des versions…
            </p>
            <template v-if="comparison">
              <JournalComparisonView :comparison="comparison" />
              <p v-if="!comparison.sections.length">
                Aucune différence à comparer pour cette séance.
              </p>
              <div
                v-else
                class="review-actions"
              >
                <template v-if="hasConflict">
                  <p>Choisissez la version à conserver pour les rubriques à départager.</p>
                  <Button
                    type="button"
                    variant="outlined"
                    :disabled="working || reading"
                    @click="keep('local')"
                  >
                    Garder Café Latte
                  </Button>
                  <Button
                    type="button"
                    variant="outlined"
                    :disabled="working || reading"
                    @click="keep('remote')"
                  >
                    Garder PRONOTE
                  </Button>
                </template>
                <Button
                  v-else-if="row.item"
                  type="button"
                  variant="outlined"
                  @click="$emit('open', row.item)"
                >
                  <Pencil :size="15" />Ouvrir la séance
                </Button>
                <Button
                  v-if="hasDraft"
                  type="button"
                  variant="link"
                  severity="danger"
                  :disabled="working || reading"
                  @click="restore(row.item)"
                >
                  <RotateCcw :size="15" />{{ hasConflict ? 'Tout rétablir depuis PRONOTE' : 'Rétablir la version PRONOTE' }}
                </Button>
              </div>
            </template>
            <ActionFeedback
              v-if="feedbackItem === row.id"
              :message="message"
              :progress="progress"
              :failed="failed"
            />
          </template>
        </div>
      </article>
    </div>
  </section>
</template>

<style scoped lang="scss">
.journal-review {
  container-type: inline-size;
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: var(--space-5);

  > header {
    margin-block-end: 0;
  }

  .review-heading, .review-actions, .text-button {
    display: flex;
    align-items: center;
    gap: var(--space-2);
  }

  .review-heading {
    justify-content: space-between;
    flex-wrap: wrap;
  }

  .journal-intro, .review-body p {
    color: var(--muted);
    line-height: 1.5;
    font-size: var(--text-md);
  }

  .journal-intro {
    margin: var(--space-2) 0 0;
  }

  .review-body p {
    margin: var(--space-2) 0 var(--space-4);
  }

  .review-list {
    display: grid;
    gap: var(--space-2);
  }
}

.review-bulk {
  display: flex;
  justify-content: space-between;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-3);
  padding: var(--space-4);
  background: var(--panel-tint);
  border-radius: var(--radius-lg);

  .bulk-actions {
    display: grid;
    grid-template-columns: repeat(2, 1fr);
    gap: var(--space-2);

    @container (width < 36rem) {
      width: 100%;
      grid-template-columns: minmax(0, 1fr);
    }
  }
}

.lesson-review {
  min-width: 0;
  border: 1px solid var(--line);
  border-radius: var(--radius-lg);

  &:has([aria-expanded='true']) {
    border-color: var(--control-border);
  }
}

.review-toggle {
  display: flex;
  align-items: center;
  width: 100%;
  gap: var(--space-3);
  padding: var(--space-3) var(--space-4);
  text-align: start;
  border-radius: inherit;
  background: var(--page);

  &:hover, &[aria-expanded='true'] {
    background: var(--paper);
  }

  &[aria-expanded='true'] > svg {
    transform: rotate(180deg);
  }

  time {
    display: grid;
    place-items: center;
    min-width: 2.8rem;
    padding: var(--space-1);
    border: 1px solid var(--line);
    border-radius: var(--radius-md);
    line-height: 1.1;
    background: var(--page);
    color: var(--roast-dark);

    strong {
      font: 1.35rem var(--serif);
    }

    small {
      font-size: var(--text-xs);
    }
  }

  > svg {
    flex: none;
    color: var(--muted);
  }
}

.lesson-name {
  display: grid;
  flex: 1;
  gap: var(--space-1);
  min-width: 0;
  overflow-wrap: anywhere;

  small {
    color: var(--muted);
  }
}

.review-state {
  padding: var(--space-1) var(--space-2);
  border-radius: var(--radius-sm);
  background: var(--panel-tint);
  color: var(--roast-dark);
  font-size: var(--text-xs);
  font-weight: var(--weight-semibold);

  &.disputed {
    background: var(--accent-tint);
  }
}

.review-body {
  padding: var(--space-4);
  border-top: 1px solid var(--line);

  .review-actions:not(:last-child) {
    margin-block-end: var(--space-4);
  }
}

.review-actions {
  flex-wrap: wrap;
  margin-top: var(--space-4);

  p {
    flex-basis: 100%;
    margin: 0;
  }
}

@container (width < 30rem) {
  .review-toggle {
    display: grid;
    grid-template-columns: auto 1fr auto;
    gap: var(--space-1) var(--space-3);

    time, > svg {
      grid-row: 1 / 3;
    }

    > svg {
      grid-column: 3;
    }

    .lesson-name, .review-state {
      grid-column: 2;
    }

    .review-state {
      justify-self: start;
    }
  }
}
</style>
