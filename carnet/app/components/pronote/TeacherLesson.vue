<script setup lang="ts">
import type { LessonCategory } from '#shared/lesson-categories'
import { type JournalAccess, journalIsReadOnly } from '#shared/teacher-journal'
import { isJournalBusy } from '~/utils/api-response'
import { errorText } from '~/utils/planner'
import { type JournalField, journalFields, type JournalText } from '#shared/journal'

const props = defineProps<{ itemId: string }>()
const emit = defineEmits<{ close: [], connections: [] }>()
const { items, accountRequest, reloadItems } = useWorkspace()
const item = computed(() => items.value.find(i => i.id === props.itemId))
type Result = {
  connectPortal?: string
  journalAccess?: JournalAccess
  journalMissing?: boolean
  published?: boolean
  nextDue?: string
  publication?: string
  provider?: string
  categories?: LessonCategory[]
  key: string
  fields: Record<JournalField, { state: string, value?: string, reason?: string, whole?: boolean }>
  remote: JournalText
  local: JournalText
}
const result = ref<Result>(),
  busy = ref(false),
  message = ref(''),
  failed = ref(false)
const reconnectPortal = ref<string>()
const readOnly = computed(() => journalIsReadOnly(result.value?.journalAccess ?? item.value?.data.journalAccess))
const acknowledged = ref<Partial<Record<JournalField, boolean>>>({})
const categoryIndex = ref(-1), choices = ref<string[]>([]), selectedType = ref('')
async function categoryAction(index: number, apply = false) {
  const snapshot = result.value, blocks = snapshot?.categories
  if (busy.value || !snapshot || !blocks?.[index]) return
  reconnectPortal.value = undefined
  busy.value = true
  failed.value = false
  message.value = ''
  try {
    const reply = await accountRequest<{ options?: string[], key?: string, confirmed?: boolean }>('integrations/teacher', 'POST', {
      action: apply ? 'categorySet' : 'categoryChoices',
      key: snapshot.key,
      blocks,
      index,
      itemId: props.itemId,
      ...(apply && { value: selectedType.value })
    })
    if (apply) {
      categoryIndex.value = -1
      if (!reply.confirmed) throw new Error('PRONOTE n’a pas confirmé le type.')
      busy.value = false
      await exchange()
      if (result.value && !failed.value) message.value = 'Type enregistré et relu dans PRONOTE.'
    }
    else {
      choices.value = reply.options || []
      if (reply.key) snapshot.key = reply.key
      const draft = item.value?.data.categoryDrafts?.[blocks[index].key] || (blocks.length === 1 && item.value?.data.categoryDrafts?.single)
      selectedType.value = draft && choices.value.includes(draft) ? draft : blocks[index].name
      categoryIndex.value = index
    }
  }
  catch (e) {
    categoryIndex.value = -1
    failed.value = !isJournalBusy(e)
    reconnectPortal.value = teacherReconnectPortal(e)
    message.value = errorText(e)
  }
  finally { busy.value = false }
}
const labels: Record<string, string> = {
  published: 'À jour dans l’emploi du temps PRONOTE',
  unpublished: 'Aucun texte publié dans l’emploi du temps pour cette séance',
  localDraft: 'Votre préparation locale est conservée. Connectez votre espace professeur pour la publier.',
  pulled: 'Importé depuis PRONOTE',
  equal: 'À jour',
  write: 'Prêt à envoyer',
  conflict: 'Deux versions à départager dans la rubrique PRONOTE',
  nativeManual: 'Utilisez la saisie PRONOTE pour cette modification.',
  unavailable: 'Champ indisponible'
}
async function exchange(field?: JournalField) {
  if (busy.value) return
  categoryIndex.value = -1
  reconnectPortal.value = undefined
  busy.value = true
  failed.value = false
  message.value = ''
  try {
    const details
      = field && result.value
        ? {
            field,
            publishWholeJournal: acknowledged.value[field] === true,
            key: result.value.key,
            value: result.value.fields[field].value,
            expected: result.value.remote[field]
          }
        : {}
    result.value = await accountRequest<Result>('integrations/teacher', 'POST', {
      action: field ? 'write' : 'read',
      itemId: props.itemId,
      ...details
    })
    acknowledged.value = {}
    if (result.value.published) message.value = 'Envoi confirmé par une relecture du cahier PRONOTE.'
    await reloadItems()
  }
  catch (e) {
    result.value = undefined
    failed.value = !isJournalBusy(e)
    reconnectPortal.value = teacherReconnectPortal(e)
    message.value = errorText(e)
  }
  finally {
    busy.value = false
  }
}
onMounted(() => {
  void exchange()
})
</script>

<template>
  <LatteDialog
    :visible="true"
    title="Synchroniser le cahier de textes"
    @update:visible="!busy && emit('close')"
  >
    <p>
      <strong>{{ item?.data.title }}</strong> · {{ item?.data.group }}
    </p>
    <p>Relisez la séance PRONOTE pour importer les changements et comparer votre préparation.</p>
    <button
      class="button primary"
      :disabled="busy"
      @click="exchange()"
    >
      {{ busy ? 'Échange en cours…' : 'Lire la séance PRONOTE' }}
    </button>
    <p v-if="readOnly">
      La saisie du cahier est indisponible pour ce créneau. Votre préparation reste dans Café Latte.
    </p>
    <p v-else-if="result?.journalMissing">
      PRONOTE n’a renvoyé aucun cahier pour cette séance. Votre préparation est conservée dans Café Latte.
    </p>
    <div
      v-else-if="result?.connectPortal && !reconnectPortal"
      class="source-info"
    >
      <p>Reliez votre compte professeur pour modifier le cahier de cet établissement.</p>
      <TeacherReconnect
        connect
        :portal="result.connectPortal"
      />
    </div>
    <div
      v-for="(block, index) in result?.categories"
      :key="index + '-' + block.key"
      class="field-compare"
    >
      <h3>{{ block.title || 'Contenu ' + (index + 1) }}</h3>
      <p>Type de contenu · {{ block.name }}</p>
      <template v-if="categoryIndex === index">
        <label>Type dans PRONOTE
          <select
            v-model="selectedType"
            :disabled="busy"
          ><option
            v-for="name in choices"
            :key="name"
          >{{ name }}</option></select>
        </label>
        <button
          class="button"
          :disabled="busy || !choices.includes(selectedType) || selectedType === block.name"
          @click="categoryAction(index, true)"
        >
          Enregistrer le type
        </button>
      </template>
      <button
        v-else-if="!readOnly && result?.provider === 'device'"
        class="button"
        :disabled="busy || result!.categories!.filter(b => b.key === block.key).length !== 1"
        @click="categoryAction(index)"
      >
        Changer le type
      </button>
    </div>
    <article
      v-for="field in result && !result.journalMissing ? journalFields : []"
      :key="field"
      class="field-compare"
    >
      <h3>{{ field === 'content' ? 'Contenu de la séance' : 'Travail à faire' }}</h3>
      <p>{{ readOnly && result!.fields[field].state === 'localDraft' ? 'Préparation conservée dans Café Latte.' : result!.fields[field].reason || labels[result!.fields[field].state] }}</p>
      <template v-if="['conflict', 'write', 'localDraft'].includes(result!.fields[field].state)">
        <p><b>PRONOTE</b><br>{{ result!.remote[field] || 'Vide' }}</p>
        <p><b>Café Latte</b><br>{{ result!.local[field] || 'Vide' }}</p>
        <p v-if="result!.provider === 'device' && result!.fields[field].state === 'write'">
          {{ result!.publication ? 'Date de publication conservée : ' + result!.publication + '.' : 'Le cahier de cette séance sera publié à la date du jour.' }}
          <template v-if="field === 'homework' && result!.nextDue">
            Échéance proposée par PRONOTE pour un nouveau devoir : {{ result!.nextDue }}.
          </template>
        </p>
        <label v-if="result!.fields[field].whole"><input
          v-model="acknowledged[field]"
          type="checkbox"
        > Publier aussi les autres éléments de ce cahier actuellement en brouillon</label>
        <button
          v-if="result!.fields[field].state === 'write'"
          class="button"
          :disabled="busy || (result!.fields[field].whole && !acknowledged[field])"
          @click="exchange(field)"
        >
          Publier dans PRONOTE
        </button>
      </template>
    </article>
    <ActionFeedback
      :message="message"
      :failed="failed"
    >
      <TeacherReconnect
        v-if="reconnectPortal && !readOnly"
        :portal="reconnectPortal"
      />
    </ActionFeedback>
    <button
      class="text-button"
      :disabled="busy"
      @click="emit('connections')"
    >
      Ouvrir la page Pronote
    </button>
  </LatteDialog>
</template>

<style scoped lang="scss">
.field-compare {
  display: grid;
  gap: .75rem;
  justify-items: start;
  padding-top: 0.8rem;
  border-top: 1px solid var(--line);

  p {
    white-space: pre-wrap;
    overflow-wrap: anywhere;
  }
}
</style>
