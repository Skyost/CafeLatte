<script setup lang="ts">
import { Check, CircleAlert, Minus } from '@lucide/vue'
import { journalFields, type JournalComparison, type JournalField } from '#shared/journal'
import { timetableTitle } from '#shared/planner'
import { journalIsReadOnly } from '#shared/teacher-journal'
import { isJournalBusy } from '~/utils/api-response'
import { errorText, journalVisibility } from '~/utils/planner'
import { publishLesson, type PublicationOutcome, type PublicationStep } from '~/utils/journal-publication'

const props = defineProps<{
  itemId: string
  /** Send in the background: the dialog only appears when the teacher has something to decide or read. */
  quiet?: boolean
}>()
const emit = defineEmits<{ close: [], done: [message: string] }>()
const { items, accountRequest, syncJournal, resolveConflict, acknowledgeError } = useWorkspace()
const { ask } = useAsk()
const item = computed(() => items.value.find(i => i.id === props.itemId))
const outcome = ref<PublicationOutcome>(),
  step = ref<PublicationStep>(),
  comparison = shallowRef<JournalComparison>(),
  busy = ref(false),
  message = ref(''),
  refreshWarning = ref(''),
  failed = ref(false),
  reconnectPortal = ref<string>(),
  revealed = ref(!props.quiet)
const steps: Record<PublicationStep, string> = {
  read: 'Lecture de la séance dans PRONOTE…',
  type: 'Changement du type de contenu…',
  content: 'Envoi du contenu de la séance…',
  homework: 'Envoi du travail à faire…'
}
const fieldNames: Record<JournalField, string> = { content: 'Contenu de la séance', homework: 'Travail à faire' }
const states: Record<string, string> = {
  published: 'Déjà à jour dans PRONOTE',
  equal: 'Déjà à jour dans PRONOTE',
  pulled: 'Mis à jour depuis PRONOTE',
  write: 'Non envoyé',
  conflict: 'Modifié dans PRONOTE et dans Café Latte',
  localDraft: 'Conservé dans Café Latte',
  unpublished: 'Rien n’est encore envoyé pour cette séance',
  nativeManual: 'À modifier directement dans PRONOTE',
  unavailable: 'Indisponible dans PRONOTE'
}
const reply = computed(() => outcome.value?.reply)
const readOnly = computed(() => journalIsReadOnly(reply.value?.journalAccess))
const rows = computed(() => journalFields.flatMap((field) => {
  const status = reply.value?.fields[field]
  if (!status) {
    return []
  }
  const done = ['published', 'equal', 'pulled'].includes(status.state)
  const sent = done && outcome.value!.published.includes(field)
  return [{
    field,
    done,
    text: sent ? 'Envoyé vers PRONOTE' : status.reason || states[status.state] || status.state
  }]
}))
const conflicting = computed(() => journalFields.filter(field => reply.value?.fields[field]?.state === 'conflict'))
const summary = computed(() => {
  if (!outcome.value || readOnly.value || reply.value?.journalMissing || reply.value?.connectPortal || conflicting.value.length) {
    return ''
  }
  if (outcome.value.declined) {
    return 'Rien n’a été envoyé. Les autres brouillons du cahier PRONOTE n’ont pas été envoyés.'
  }
  const complete = rows.value.length > 0 && rows.value.every(row => row.done) && !outcome.value.unknownTypes.length
  if (outcome.value.published.length) {
    return complete ? 'Séance envoyée vers PRONOTE.' : 'Envoi partiel. Consultez le détail des rubriques ci-dessus.'
  }
  if (complete && (reply.value?.provider !== 'device' || (!reply.value.publication && !reply.value.automaticPublication))) {
    return 'Aucun envoi confirmé pour cette séance.'
  }
  return complete ? 'La séance est déjà à jour dans PRONOTE.' : ''
})

// Saving the lesson starts a journal synchronization, which holds the account's PRONOTE lock for a moment.
async function teacherRequest<T>(body: Record<string, unknown>) {
  for (let attempt = 1; ; attempt++) {
    try {
      return await accountRequest<T>('integrations/teacher', 'POST', body)
    }
    catch (error) {
      if (!isJournalBusy(error) || attempt >= 10) {
        throw error
      }
      await new Promise(resolve => setTimeout(resolve, 1000))
    }
  }
}
async function publish() {
  if (busy.value) {
    return
  }
  busy.value = true
  message.value = ''
  failed.value = false
  reconnectPortal.value = undefined
  comparison.value = undefined
  refreshWarning.value = ''
  outcome.value = undefined
  try {
    outcome.value = await publishLesson(
      teacherRequest,
      props.itemId,
      item.value?.data.categoryDrafts || {},
      () => ask({
        title: 'Envoyer aussi les autres brouillons ?',
        message: 'Ce cahier PRONOTE contient d’autres éléments en brouillon. Ils seront envoyés avec cette séance et deviendront visibles à la même date.',
        confirm: 'Tout envoyer',
        cancel: 'Ne rien envoyer'
      }),
      (current) => { step.value = current }
    )
    if (outcome.value.writeError) {
      throw outcome.value.writeError
    }
    if (conflicting.value.length) {
      const compared = await accountRequest<JournalComparison>('integrations/journal/comparison/' + encodeURIComponent(props.itemId))
      const sections = compared.sections.filter(section => section.conflict)
      if (sections.length) {
        comparison.value = { ...compared, sections }
      }
      else {
        message.value = 'Les versions ont changé depuis la lecture. Relisez la séance.'
      }
    }
  }
  catch (error) {
    acknowledgeError(error)
    failed.value = !isJournalBusy(error)
    reconnectPortal.value = teacherReconnectPortal(error)
    message.value = errorText(error)
  }
  finally {
    // Update both the lesson and the pending/conflict counters before closing this publication.
    try {
      await syncJournal()
    }
    catch (error) {
      acknowledgeError(error)
      refreshWarning.value = 'Le bilan du carnet n’a pas pu être actualisé. Vous pourrez le rafraîchir dans PRONOTE.'
    }
    step.value = undefined
    busy.value = false
    if (!revealed.value) {
      // A clean send only needs a toast. Anything else opens the usual dialog.
      const clean = !message.value && !refreshWarning.value && !conflicting.value.length && !outcome.value?.declined
        && !outcome.value?.unknownTypes.length && ['Séance envoyée vers PRONOTE.', 'La séance est déjà à jour dans PRONOTE.'].includes(summary.value)
      if (clean) {
        emit('done', summary.value)
        emit('close')
      }
      else {
        revealed.value = true
      }
    }
  }
}
async function keep(choice: 'local' | 'remote') {
  if (!comparison.value || busy.value) {
    return
  }
  busy.value = true
  message.value = ''
  try {
    await resolveConflict(comparison.value, choice)
  }
  catch (error) {
    acknowledgeError(error)
    failed.value = !isJournalBusy(error)
    message.value = errorText(error)
    return
  }
  finally {
    busy.value = false
  }
  // Keeping the Café Latte version still has to be sent; keeping PRONOTE's is checked by the same read.
  await publish()
}
onMounted(publish)
</script>

<template>
  <LatteDialog
    :visible="revealed"
    title="Envoyer vers PRONOTE"
    :wide="Boolean(conflicting.length)"
    @update:visible="!busy && emit('close')"
  >
    <p v-if="item">
      <LatteMetadata :items="{ group: item.data.group }">
        <strong>{{ timetableTitle(item.data) }}</strong>
      </LatteMetadata>
    </p>
    <p
      v-if="busy"
      class="publication-step"
      role="status"
    >
      {{ step ? steps[step] : 'Enregistrement du choix…' }}
    </p>
    <template v-else-if="reply">
      <p v-if="readOnly">
        La saisie du cahier est verrouillée dans PRONOTE pour ce créneau. Votre préparation reste dans Café Latte.
      </p>
      <p v-else-if="reply.journalMissing">
        Envoi interrompu. Impossible de vérifier le cahier de cette séance dans PRONOTE. Votre préparation reste dans Café Latte.
      </p>
      <LatteMessage
        v-else-if="reply.connectPortal"
        severity="info"
      >
        <p>Reliez votre compte professeur pour envoyer vers le cahier de cet établissement.</p>
        <TeacherReconnect
          connect
          :portal="reply.connectPortal"
        />
      </LatteMessage>
      <ul
        v-if="!reply.journalMissing && rows.length"
        class="publication-rows"
      >
        <li
          v-for="row in rows"
          :key="row.field"
          :class="{ done: row.done }"
        >
          <component
            :is="row.done ? Check : conflicting.includes(row.field) ? CircleAlert : Minus"
            :size="17"
            aria-hidden="true"
          />
          <span><strong>{{ fieldNames[row.field] }}</strong>{{ row.text }}</span>
        </li>
      </ul>
      <p v-if="outcome!.types.length">
        Type de contenu changé dans PRONOTE : {{ outcome!.types.join(', ') }}.
      </p>
      <p
        v-for="name in outcome!.unknownTypes"
        :key="name"
      >
        Le type « {{ name }} » n’est pas proposé par cet établissement. Choisissez-en un autre dans la séance, puis envoyez-la de nouveau.
      </p>
      <p v-if="reply.automaticPublication && !conflicting.length">
        La visibilité pour les élèves suit le réglage de PRONOTE.
      </p>
      <p v-else-if="outcome!.published.length && journalVisibility(reply.publication)">
        {{ journalVisibility(reply.publication) }} dans PRONOTE.
      </p>
      <section
        v-if="conflicting.length"
        class="publication-conflict"
        aria-labelledby="publication-conflict-title"
      >
        <h3 id="publication-conflict-title">
          Deux versions différentes
        </h3>
        <p>Choisissez la version à envoyer pour les rubriques à départager.</p>
        <JournalComparisonView
          v-if="comparison"
          :comparison="comparison"
        />
        <div
          v-if="comparison"
          class="actions"
        >
          <Button
            type="button"
            variant="outlined"
            @click="keep('remote')"
          >
            Garder la version PRONOTE
          </Button>
          <Button
            type="button"
            @click="keep('local')"
          >
            Garder et envoyer ma version
          </Button>
        </div>
      </section>
    </template>
    <ActionFeedback
      :message="message || summary"
      :failed="failed"
    >
      <TeacherReconnect
        v-if="reconnectPortal"
        :portal="reconnectPortal"
      />
    </ActionFeedback>
    <ActionFeedback :message="refreshWarning" />
    <div class="dialog-actions">
      <Button
        v-if="!busy && (message || outcome?.declined || outcome?.unknownTypes.length)"
        type="button"
        variant="link"
        @click="publish"
      >
        Réessayer
      </Button>
      <button
        type="button"
        :class="conflicting.length ? 'button' : 'button primary'"
        :disabled="busy"
        @click="emit('close')"
      >
        Fermer
      </button>
    </div>
  </LatteDialog>
</template>

<style scoped lang="scss">
.publication-step {
  color: var(--muted);
}

.publication-rows {
  display: grid;
  gap: var(--space-2);
  margin: 0;
  padding: 0;
  list-style: none;

  li {
    display: flex;
    align-items: flex-start;
    gap: var(--space-2);
    color: var(--muted);

    svg {
      flex-shrink: 0;
      margin-top: .15rem;
    }

    &.done svg {
      color: var(--crema);
    }
  }

  span {
    display: grid;
  }

  strong {
    color: var(--espresso);
  }
}

.publication-conflict {
  display: grid;
  gap: var(--space-3);
  padding-top: var(--space-4);
  border-top: 1px solid var(--line);

  h3, h4 {
    margin: 0;
  }

  .actions {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-2);
  }
}
</style>
