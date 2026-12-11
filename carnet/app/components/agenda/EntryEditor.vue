<script setup lang="ts">
import type { EntryDraftSnapshot } from '~/composables/useEntryDraft'
import { documentFor } from '#shared/lesson-document'
import { archiveFiles } from '#shared/notebook-archive'
import { copiedEvent } from '~/utils/event-clipboard'
import type { EventClipboardAction } from '~/utils/event-content'
import { clearDraftFiles, uploadDraftFiles } from '~/utils/lesson-files'
import { hasPronoteTimetable, timetableNotice } from '#shared/planner'
import { journalIsReadOnly } from '#shared/teacher-journal'
import { assignmentsOf, homeworkText } from '#shared/assignments'
import { CalendarClock, Check, Copy, NotebookPen, Plus, Send, Trash2, Users } from '@lucide/vue'
import type { ItemData, PlannerItem } from '~/composables/useWorkspace'
import { dateKey, errorText, formatDate, hour, kindNames, localInput } from '~/utils/planner'
import { copyOfEntry } from '~/utils/repeat'
import LatteDialog from '~/components/ui/LatteDialog.vue'

const props = defineProps<{
  item?: PlannerItem
  initialKind: ItemData['kind']
  day: Date
  /** Entry to copy into a new one, without its school links or identifiers. */
  template?: ItemData
  updated?: boolean
  transferredDraft?: EntryDraftSnapshot
  /** Save requested before the editor moved to the updated revision, resumed once the draft applies cleanly. */
  resumeSave?: 'save' | 'publish'
  notice?: string
  reconnectPortal?: string
  /** Open the homework section with a fresh assignment ready to type. */
  addHomework?: boolean
  clipboardAction?: EventClipboardAction
  /** Show the form beside the week, as in the journal editing layout, instead of in a dialog. */
  inline?: boolean
}>()
const emit = defineEmits<{ review: [resume?: 'save' | 'publish'], close: [], saved: [string], exchange: [string], deleted: [string], duplicate: [ItemData] }>()
const { save, saveMany, remove, items, mode, email, accountRequest, setLessonTypeHidden, acknowledgeError } = useWorkspace()
const { ask } = useAsk()
const { sendOnSave } = useJournalEditing()
const original = computed<Partial<ItemData>>(() => {
  const data = props.item?.data ?? (props.template ? copyOfEntry(props.template) : {})
  return JSON.parse(JSON.stringify(data))
})
const linkedTimetable = computed(() => hasPronoteTimetable(original.value))
const school = computed(() => {
  const portal = original.value.schoolPortal
  const url = portal && URL.canParse(portal) ? new URL(portal) : null
  return url?.protocol === 'https:' && !url.username && !url.password ? url : null
})
const classes = computed(() => [...new Set(items.value.flatMap(({ data }) =>
  data.group && (!original.value.schoolId || data.schoolId === original.value.schoolId) ? [data.group] : []
))].sort((a, b) => a.localeCompare(b, 'fr', { numeric: true })))
const classList = useId()

/** Initialize the editable fields from a detached snapshot, both on opening and on a clean refresh. */
function entryFields(data: Partial<ItemData>) {
  const kind = data.kind ?? props.initialKind
  const scheduled = ['lesson', 'meeting', 'council'].includes(kind)
  const initialStart = new Date(props.day)
  initialStart.setHours(8, 0, 0, 0)
  return {
    kind,
    title: data.title ?? '',
    group: data.group ?? '',
    location: data.location ?? '',
    start: data.start ? localInput(data.start) : scheduled ? localInput(initialStart) : '',
    end: data.end ? localInput(data.end) : scheduled ? localInput(new Date(initialStart.getTime() + 3600000)) : '',
    courseId: data.courseId ?? '',
    primaryId: data.contentId,
    primaryCategory: data.plannedCategory,
    lessonTitle: data.lessonTitle ?? '',
    content: data.content ?? '',
    contentOps: documentFor(data),
    attachments: data.attachments ?? [],
    todos: data.todos ?? [],
    hidden: data.hidden === true,
    publicationDate: data.publicationDate ?? '',
    reminder: data.reminderMinutes ?? undefined,
    assignments: assignmentsOf(data).map(row => ({ ...row, attachments: row.attachments || [] }))
  }
}
const fields = reactive(entryFields(original.value))
const libraryCourses = computed(() => items.value.filter(row => row.data.kind === 'course'))
const selectedCourse = computed(() => libraryCourses.value.find(row => row.id === fields.courseId)?.data)
const {
  kind, title, group, location, start, end, primaryId, primaryCategory, lessonTitle, content, contentOps,
  attachments, todos, hidden, publicationDate, reminder, assignments
} = toRefs(fields)
// A recovered council draft selects the same option as a newly created event.
const formKind = computed(() => kind.value === 'council' ? 'meeting' : kind.value)
const readOnlyJournal = computed(() => journalIsReadOnly(original.value.journalAccess))
// Saving first, then sending the journal is only possible for a lesson linked to a school and stored in the account.
const canPublish = computed(() => !!props.item?.data.schoolId && kind.value === 'lesson' && mode.value === 'account' && !readOnlyJournal.value)
// In the journal editing layout, every save can also send the lesson to PRONOTE.
const sendsOnSave = computed(() => props.inline && sendOnSave.value && canPublish.value)
const blocks = useLessonBlocks(original, readOnlyJournal, { primaryId, primaryCategory, lessonTitle, content, contentOps, attachments })
const { editorVersion, observedCategories, categoryDrafts, categoryOptions, extraBlocks, contentRows, setCategory, setBlockText, addBlock, removeBlock } = blocks
const hiddenByRule = computed(() => items.value.find(row => row.id === props.item?.id)?.hiddenByRule === true)
const pendingRule = ref<boolean>()
async function changeVisibilityRule(hidden: boolean) {
  if (!props.item || pendingRule.value !== undefined) {
    return
  }
  pendingRule.value = hidden
  message.value = ''
  try {
    await setLessonTypeHidden(props.item.data, pendingRule.value)
  }
  catch (error) {
    acknowledgeError(error)
    message.value = errorText(error)
  }
  finally { pendingRule.value = undefined }
}
const activeTransfers = ref(0)
const fileBusy = computed(() => activeTransfers.value > 0)
function trackTransfer(started: boolean) {
  activeTransfers.value += started ? 1 : -1
}
const todoInput = ref('')
const scheduled = computed(() => ['lesson', 'meeting', 'council'].includes(kind.value))
const canRepeat = computed(() => !props.item && scheduled.value)
const repeatFields = useTemplateRef<{ repeats: ItemData[], incomplete: boolean }>('repeatFields')
// Occurrences created after the first one, once the repetition is valid.
const repeats = computed<ItemData[]>(() => repeatFields.value?.repeats ?? [])
const working = ref(false)
const message = ref('')
const owner = mode.value === 'account' ? email.value : 'local'
const creationSlot = (props.initialKind === 'note' || props.initialKind === 'task' ? props.initialKind : props.initialKind + ':' + localInput(props.day).slice(0, 10))
  + (props.template ? ':copy' : '')
const draftKey = entryDraftPrefix(owner) + (props.item?.id || creationSlot)
const draft = useEntryDraft(draftKey, reactive({
  courseId: toRef(fields, 'courseId'), kind, title, group, location, start, end, reminder, content, contentOps, lessonTitle,
  primaryId, primaryCategory, attachments, todos, todoInput, hidden, publicationDate, ...blocks.draftFields,
  // Focusing a new, empty homework row is not an edit to the saved lesson.
  assignments: computed({
    get: () => assignments.value.filter(row => row.id || row.text.trim() || row.due || row.attachments.length),
    set: (rows: typeof assignments.value) => { assignments.value = rows }
  })
}), props.item?.id, () => mode.value === 'local' ? owner === 'local' : mode.value === 'account' && email.value === owner, props.transferredDraft)
// The parent only supplies a newer item in place while this form has no pending edits.
watch(() => props.item, () => {
  const data = original.value
  Object.assign(fields, entryFields(data))
  blocks.reload(data)
  draft.resetBaseline()
})
// Keep an active editor and its file operations mounted when a newer revision arrives.
const composing = ref(false)
defineExpose({
  hasActiveDraft: () => composing.value || draft.dirty.value || fileBusy.value || working.value || pendingRule.value !== undefined || !!props.addHomework,
  snapshot: draft.snapshot,
  /** Save before another lesson opens. False when the form stays open with a message. */
  submit: () => persist(false, sendsOnSave.value),
  /** Apply a context-menu command to the visible draft, unsaved edits included. Its notice shows in the form. */
  clipboard: (action: EventClipboardAction) => action === 'copy' ? copyContent() : pasteContent(action === 'replace')
})
// After opening the saved or recovered entry, the native disclosure belongs to the user.
const initiallyOpenReminder = reminder.value != null || hidden.value || props.item?.hiddenByRule === true
const filePrefix = owner === 'local' ? undefined : entryDraftPrefix(owner) + draft.id + '/'

const loadLibrary = useLessonLibrary(props.item?.id, mode.value === 'account' && !!props.item?.data.schoolId,
  () => [attachments.value, ...extraBlocks.value.map(b => b.block.attachments), ...assignments.value.map(a => a.attachments)], trackTransfer)
const clipboard = useEntryClipboard({
  original, kind, title, lessonTitle, content, contentOps, attachments, assignments, blocks, readOnly: readOnlyJournal,
  draftId: draft.id, filePrefix, loadLibrary, trackTransfer,
  busy: () => working.value || fileBusy.value || draft.conflicting.value
})
const { notice: clipboardNotice, disabled: clipboardDisabled, copy: copyContent, paste: pasteContent } = clipboard
// A context-menu action uses the same recovered draft and PRONOTE read as opening the lesson.
const copyingFromAgenda = ref(props.clipboardAction === 'copy' && !draft.conflicting.value)
onMounted(async () => {
  if (!props.clipboardAction || draft.conflicting.value) {
    return
  }
  if (props.clipboardAction === 'copy') {
    if (await copyContent()) {
      emit('saved', clipboardNotice.value)
      emit('close')
    }
    else {
      copyingFromAgenda.value = false
    }
  }
  else {
    await pasteContent(props.clipboardAction === 'replace')
  }
})
function finishDraft() {
  draft.finish()
  if (filePrefix) {
    void clearDraftFiles(filePrefix).catch(() => {})
  }
}
async function closeEditor() {
  if (!working.value && !fileBusy.value && pendingRule.value === undefined && await draft.guard()) {
    emit('close')
  }
}
async function discardDraft() {
  if (working.value || fileBusy.value) {
    return
  }
  if (!await ask({ title: 'Abandonner le brouillon ?', message: 'Les modifications non enregistrées de cette fiche seront perdues.', confirm: 'Abandonner', danger: true })) {
    return
  }
  finishDraft()
  emit('close')
}
function resolveDraft(restore: boolean) {
  draft.resolve(restore)
  editorVersion.value++
  if (restore && props.resumeSave) {
    void persist(false, props.resumeSave === 'publish')
  }
}
// A save interrupted by a newer revision continues on it, unless both versions changed the same field.
onMounted(() => {
  if (props.resumeSave && !draft.conflicting.value) {
    void persist(false, props.resumeSave === 'publish')
  }
})
const lastLesson = computed(() => {
  if (kind.value !== 'lesson' || !group.value.trim() || !start.value) {
    return undefined
  }
  return items.value
    .filter(
      i =>
        !i.deleted && !i.data.hidden && !i.hiddenByRule
        && i.id !== props.item?.id
        && i.data.schoolId === original.value.schoolId
        && i.data.kind === 'lesson'
        && i.data.group?.trim().toLocaleLowerCase() === group.value.trim().toLocaleLowerCase()
        && i.data.start
        && Date.parse(i.data.start) < Date.parse(start.value)
    )
    .sort((a, b) => Date.parse(b.data.start!) - Date.parse(a.data.start!))[0]
})
function addTodo() {
  if (todoInput.value.trim()) {
    todos.value.push({ id: crypto.randomUUID(), text: todoInput.value.trim(), done: false })
    todoInput.value = ''
  }
}
function startChanged(value: string) {
  const previous = Date.parse(start.value)
  const duration = end.value && previous ? Date.parse(end.value) - previous : 3600000
  start.value = value
  if (value && scheduled.value) {
    end.value = localInput(new Date(Date.parse(value) + Math.max(60000, duration)))
  }
}
/** Save, delete or save and send the entry. Resolves true once the change is stored or handed to the updated revision. */
async function persist(deleting = false, exchange = false): Promise<boolean> {
  if (working.value || fileBusy.value || pendingRule.value !== undefined || draft.conflicting.value) {
    return false
  }
  if (props.updated) {
    // Save on the updated revision rather than overwrite it. Deleting still asks to review it first.
    emit('review', deleting ? undefined : exchange ? 'publish' : 'save')
    return !deleting
  }
  message.value = ''
  if (!deleting && !title.value.trim()) {
    message.value = 'Indiquez un titre.'
    return false
  }
  if (
    !deleting && !linkedTimetable.value
    && scheduled.value
    && (!start.value || !end.value || Date.parse(end.value) <= Date.parse(start.value))
  ) {
    message.value = 'La fin doit suivre le début.'
    return false
  }
  if (!deleting && repeatFields.value?.incomplete) {
    message.value = 'Choisissez une date de fin de répétition après le premier cours.'
    return false
  }
  if (!deleting && todoInput.value.trim()) {
    addTodo()
  }
  working.value = true
  try {
    if (deleting && props.item) {
      await remove(props.item.id, props.item.revision)
    }
    else {
      const data: ItemData = {
        ...original.value,
        kind: kind.value,
        title: linkedTimetable.value ? original.value.title ?? '' : title.value.trim()
      }
      if (scheduled.value || kind.value === 'task') {
        if (!linkedTimetable.value) {
          data.start = start.value ? new Date(start.value).toISOString() : undefined
          data.end = scheduled.value ? new Date(end.value).toISOString() : undefined
        }
        data.reminderMinutes = data.start ? reminder.value : undefined
      }
      if (scheduled.value) {
        if (!linkedTimetable.value) {
          data.group = group.value.trim()
          data.location = location.value.trim()
        }
        data.todos = todos.value
      }
      if (kind.value === 'lesson') {
        data.hidden = hidden.value
        data.courseId = fields.courseId || undefined
      }
      else {
        data.content = content.value.trim()
      }
      if (kind.value === 'lesson' && !readOnlyJournal.value) {
        data.contentId = primaryId.value
        data.plannedCategory = primaryCategory.value
        data.content = content.value
        data.contentOps = contentOps.value
        data.categoryDrafts = Object.fromEntries(categoryDrafts)
        data.lessonTitle = lessonTitle.value.trim()
        data.attachments = attachments.value
        if (original.value.additionalContents || extraBlocks.value.length) {
          data.additionalContents = extraBlocks.value.map(b => b.block)
        }
        data.assignments = assignments.value
          .map(row => ({ ...row, text: row.text.trim() }))
          .filter(row => row.text || row.attachments.length)
        data.homework = homeworkText(data.assignments)
        data.publicationDate = publicationDate.value || undefined
      }
      if (filePrefix) {
        const check = () => {
          if (owner !== email.value || mode.value !== 'account') {
            throw Error('Le carnet ouvert a changé.')
          }
        }
        await uploadDraftFiles(filePrefix, archiveFiles([{ id: draft.id, data }]), accountRequest, check)
        check()
      }
      const stored = repeats.value.length
        ? (await saveMany([{ id: draft.id, data }, ...repeats.value.map(entry => ({ id: crypto.randomUUID(), data: { ...entry, group: data.group, location: data.location, reminderMinutes: data.reminderMinutes } }))]))[0]!
        : await save(data, draft.id, props.item?.revision ?? 0)
      if (exchange) {
        finishDraft()
        emit('close')
        emit('exchange', stored.id)
        return true
      }
    }
    finishDraft()
    if (deleting) {
      emit('deleted', props.item!.id)
    }
    else {
      emit('saved', repeats.value.length ? (repeats.value.length + 1) + ' ' + (kind.value === 'lesson' ? 'cours ajoutés' : 'événements ajoutés') + ' à l’agenda.' : 'Modifications enregistrées.')
    }
    emit('close')
    return true
  }
  catch (err) {
    message.value = errorText(err)
    return false
  }
  finally {
    working.value = false
  }
}
const dialogTitle = computed(() => props.item
  ? kindNames[kind.value]
  : props.template
    ? 'Copie de « ' + props.template.title + ' »'
    : scheduled.value
      ? 'Ajouter à l’agenda'
      : {
          ...kindNames,
          lesson: 'Nouveau cours',
          meeting: 'Nouvel événement',
          task: 'Nouvelle tâche',
          note: 'Nouvelle note',
          board: 'Nouvel écran',
          link: 'Nouveau lien',
          lessonVisibility: kindNames.lessonVisibility
        }[formKind.value])
// The inline editor names the lesson itself, its day and its slot, like a page of the journal.
const inlineSchedule = computed(() => {
  const from = original.value.start
  if (!from) {
    return ''
  }
  const day = formatDate(from, { weekday: 'long', day: 'numeric', month: 'long' })
  return day.charAt(0).toUpperCase() + day.slice(1) + ' · ' + hour(from) + (original.value.end ? ' – ' + hour(original.value.end) : '')
})
</script>

<template>
  <component
    :is="inline ? 'section' : LatteDialog"
    v-bind="inline
      ? { 'class': 'inline-entry', 'aria-labelledby': 'inline-entry-title' }
      : { 'wide': true, 'visible': !copyingFromAgenda, 'title': dialogTitle, 'onUpdate:visible': closeEditor }"
  >
    <header
      v-if="inline"
      class="inline-head"
    >
      <p
        v-if="item && kind === 'lesson'"
        class="inline-kicker"
      >
        {{ [item.data.group, item.data.location].filter(Boolean).join(' · ') || kindNames.lesson }}
      </p>
      <h2 id="inline-entry-title">
        {{ item ? title || dialogTitle : dialogTitle }}
      </h2>
      <p
        v-if="item && inlineSchedule"
        class="inline-when"
      >
        {{ inlineSchedule }}
      </p>
    </header>
    <form
      class="entry-form"
      @compositionstart="composing = true"
      @compositionend="composing = false"
      @submit.prevent="persist(false, ($event as SubmitEvent).submitter?.getAttribute('value') === 'publish')"
    >
      <LatteMessage
        v-if="updated"
        severity="info"
      >
        <p>La séance a été actualisée pendant votre saisie. Vos modifications sont conservées en brouillon.</p>
        <Button
          variant="outlined"
          type="button"
          :disabled="fileBusy || working || pendingRule !== undefined"
          @click="emit('review')"
        >
          Revoir la fiche actualisée
        </Button>
      </LatteMessage>
      <LatteMessage
        v-if="draft.conflicting.value"
        severity="error"
      >
        <p>La fiche a changé depuis votre brouillon. La version enregistrée est affichée.</p>
        <Button
          variant="outlined"
          type="button"
          @click="resolveDraft(true)"
        >
          Reprendre mes modifications
        </Button>
        <Button
          variant="link"
          type="button"
          @click="resolveDraft(false)"
        >
          Écarter mon brouillon
        </Button>
      </LatteMessage>
      <LatteMessage
        v-else-if="draft.unavailable.value && draft.dirty.value"
        severity="error"
      >
        Le navigateur ne peut pas conserver le brouillon. Gardez cette fiche ouverte jusqu’à son enregistrement.
      </LatteMessage>
      <LatteMessage
        v-else-if="draft.restored.value"
        severity="info"
      >
        Votre brouillon a été repris sur cet appareil.
      </LatteMessage>
      <LatteMessage
        v-if="notice && !(readOnlyJournal && reconnectPortal)"
        severity="info"
      >
        <p>{{ notice }}</p>
        <TeacherReconnect
          v-if="reconnectPortal && !readOnlyJournal"
          :portal="reconnectPortal"
        />
      </LatteMessage>
      <IconChoiceGroup
        v-if="scheduled && !item"
        :model-value="formKind"
        label="Type d’entrée"
        :options="[
          { value: 'lesson', label: kindNames.lesson, icon: NotebookPen },
          { value: 'meeting', label: kindNames.meeting, icon: Users },
        ]"
        @update:model-value="kind = $event"
      />
      <LatteMessage
        v-if="timetableNotice(original)"
        severity="info"
      >
        <strong>{{ original.sourceStatus === 'absent' ? 'Cours absent du dernier calendrier PRONOTE. Vérifiez la séance.' : timetableNotice(original) }}</strong>
      </LatteMessage>
      <LatteSelect
        v-if="kind === 'lesson' && libraryCourses.length"
        v-model="fields.courseId"
        label="Fiche dans Mes séances"
        searchable
        :options="[{ label: 'Aucune fiche liée', value: '' }, ...libraryCourses.map(course => ({ label: course.data.title, value: course.id }))]"
      />
      <Button
        v-if="selectedCourse && kind === 'lesson' && !readOnlyJournal"
        type="button"
        variant="link"
        :disabled="clipboardDisabled"
        @click="pasteContent(false, selectedCourse)"
      >
        <Plus :size="15" />Ajouter le contenu de la fiche au cahier
      </Button>
      <template v-if="linkedTimetable && inline" />
      <div
        v-else-if="linkedTimetable"
        class="timetable-source"
      >
        <p><strong>{{ title }}</strong></p>
        <small>Emploi du temps PRONOTE, en lecture seule</small>
        <dl class="timetable-facts">
          <div
            v-for="(value, label) in {
              'Début': original.start && formatDate(original.start, { dateStyle: 'short', timeStyle: 'short' }),
              'Fin': original.end && formatDate(original.end, { dateStyle: 'short', timeStyle: 'short' }),
              'Classe ou groupe': group,
              'Salle': location,
            }"
            :key="label"
          >
            <dt>{{ label }}</dt><dd>{{ value || 'Non renseigné' }}</dd>
          </div>
        </dl>
      </div>
      <template v-else>
        <label>{{ kind === 'lesson' ? 'Matière ou intitulé du cours' : 'Titre' }}<InputText
          v-model="title"
          maxlength="200"
          required
          autofocus
          :placeholder="kind === 'lesson' ? 'Ex. Mathématiques' : kind === 'task' ? 'Ex. Rendre les copies' : scheduled ? 'Ex. Réunion parents-professeurs' : 'Titre'"
        /></label>
        <fieldset
          v-if="scheduled || kind === 'task'"
          class="when-fields"
        >
          <legend class="sr-only">
            {{ kind === 'task' ? 'Échéance' : 'Date, horaires et lieu' }}
          </legend>
          <div class="field-row">
            <label>{{ kind === 'task' ? 'Échéance · facultative' : 'Début' }}
              <InputText
                type="datetime-local"
                :model-value="start"
                :required="scheduled"
                @update:model-value="startChanged($event ?? '')"
              />
            </label>
            <label v-if="scheduled">Fin<InputText
              v-model="end"
              type="datetime-local"
              required
            /></label>
          </div>
          <div
            v-if="scheduled"
            class="field-row"
          >
            <label>Classe<InputText
              v-model="group"
              :list="classList"
              maxlength="120"
              placeholder="Ex. 4ᵉ B"
            /></label>
            <label>Salle<InputText
              v-model="location"
              maxlength="160"
              placeholder="Ex. B12"
            /></label>
          </div>
          <datalist :id="classList">
            <option
              v-for="name in classes"
              :key="name"
              :value="name"
            />
          </datalist>
          <RepeatFields
            v-if="canRepeat"
            ref="repeatFields"
            :kind="kind"
            :title="title"
            :start="start"
            :end="end"
            :day="day"
          />
        </fieldset>
      </template>
      <TodoChecklist
        v-if="scheduled"
        v-model="todos"
        v-model:pending="todoInput"
      />
      <PreviousLesson
        v-if="lastLesson"
        :lesson="lastLesson"
      />
      <section
        v-if="kind === 'lesson'"
        class="lesson-content"
        aria-labelledby="lesson-content-title"
      >
        <EventContentActions
          :source="copiedEvent?.content.source"
          :read-only="readOnlyJournal"
          :disabled="clipboardDisabled"
          :feedback="clipboardNotice"
          @copy="copyContent"
          @paste="pasteContent"
        >
          <h3
            id="lesson-content-title"
            class="form-section"
          >
            <NotebookPen
              :size="18"
              aria-hidden="true"
            />Cahier de textes
          </h3>
        </EventContentActions>
        <LatteMessage
          v-if="readOnlyJournal"
          severity="info"
        >
          La saisie est indisponible dans PRONOTE pour ce créneau. Vous pouvez modifier votre pense-bête et votre rappel.
        </LatteMessage>
        <p v-if="!readOnlyJournal && observedCategories.length > 1 && categoryDrafts.get('single')">
          Vous aviez préparé le type « {{ categoryDrafts.get('single') }} ». Choisissez le contenu auquel il s’applique.
        </p>
        <LessonContentBlock
          v-for="(row, i) in contentRows"
          :key="row.key"
          v-model:block="row.block"
          class="lesson-block"
          :index="i"
          :several="extraBlocks.length > 0"
          :categories="row.categories"
          :category-options="categoryOptions"
          :read-only="readOnlyJournal"
          :editor-key="readOnlyJournal ? 'locked' : i === 0 ? editorVersion : row.key"
          :revision="item?.revision"
          :item-id="item?.id"
          :draft-prefix="filePrefix"
          :load-library="loadLibrary"
          :file-busy="fileBusy"
          @category="(category, value) => setCategory(i, category, value)"
          @text="(text, ops) => setBlockText(i, text, ops)"
          @remove="removeBlock(i)"
          @busy="trackTransfer"
        />
        <Button
          v-if="!readOnlyJournal"
          type="button"
          variant="link"
          class="add-content"
          @click="addBlock"
        >
          <Plus :size="16" />Ajouter un contenu
        </Button>
      </section>
      <section
        v-else-if="scheduled || (kind === 'task' && start)"
        class="lesson-content"
      >
        <EventContentActions
          :source="copiedEvent?.content.source"
          :read-only="false"
          :disabled="clipboardDisabled"
          :feedback="clipboardNotice"
          @copy="copyContent"
          @paste="pasteContent"
        >
          <label for="event-notes">Notes</label>
        </EventContentActions>
        <Textarea
          id="event-notes"
          v-model="content"
          rows="3"
          maxlength="16000"
        />
      </section>
      <label v-else>Notes<Textarea
        v-model="content"
        rows="3"
        maxlength="16000"
      /></label>
      <AssignmentList
        v-if="kind === 'lesson'"
        v-model="assignments"
        :add-on-open="addHomework && !draft.conflicting.value"
        :read-only="readOnlyJournal"
        :item-id="item?.id"
        :draft-prefix="filePrefix"
        :load-library="loadLibrary"
        :file-busy="fileBusy"
        @busy="trackTransfer"
      />
      <PublicationDateField
        v-if="canPublish"
        v-model="publicationDate"
        :observed="original.journalPublication"
        :lesson-day="original.start && dateKey(original.start)"
        :disabled="working"
      />
      <details
        v-if="(scheduled || kind === 'task') && (start || kind === 'lesson')"
        class="event-details"
        :open="initiallyOpenReminder"
      >
        <summary>
          <CalendarClock
            :size="17"
            aria-hidden="true"
          />{{ kind === 'lesson' ? 'Rappel et affichage' : 'Rappel' }}
        </summary>
        <div class="event-fields">
          <ReminderField
            v-if="start"
            :key="original.reminderMinutes ?? 'none'"
            v-model="reminder"
          />
          <label
            v-if="kind === 'lesson'"
            class="check-label"
          ><Checkbox
            v-model="hidden"
            binary
          /> Masquer ce cours de l’agenda</label>
          <label
            v-if="item && kind === 'lesson'"
            class="check-label visibility-rule"
          ><Checkbox
            binary
            :model-value="pendingRule ?? hiddenByRule"
            :disabled="pendingRule !== undefined || working"
            @update:model-value="changeVisibilityRule"
          /><span>Masquer tous les cours « {{ item.data.title }} »<small>
            Règle immédiate pour les séances actuelles et futures
            {{ school ? 'de ' + school.host : item.data.schoolId || item.data.visibilitySchool ? 'de cet établissement' : 'sans établissement' }}.
          </small></span></label>
        </div>
      </details>
      <div class="dialog-actions">
        <Button
          v-if="item"
          type="button"
          severity="danger"
          variant="text"
          aria-label="Supprimer"
          title="Supprimer"
          :disabled="working || fileBusy"
          @click="persist(true)"
        >
          <template #icon>
            <Trash2 :size="18" />
          </template>
        </Button>
        <Button
          v-if="item && !linkedTimetable && kind !== 'board' && kind !== 'link'"
          type="button"
          variant="text"
          aria-label="Dupliquer"
          title="Dupliquer"
          :disabled="working || fileBusy || draft.dirty.value"
          @click="emit('duplicate', item.data)"
        >
          <template #icon>
            <Copy :size="18" />
          </template>
        </Button>
        <Button
          v-if="draft.dirty.value"
          type="button"
          variant="link"
          @click="discardDraft"
        >
          Abandonner le brouillon
        </Button>
        <div class="save-actions">
          <label
            v-if="inline && canPublish"
            class="check-label send-on-save"
          ><Checkbox
            v-model="sendOnSave"
            binary
          /> Envoyer vers PRONOTE à chaque enregistrement</label>
          <Button
            type="submit"
            :value="sendsOnSave ? 'publish' : undefined"
            :disabled="working || fileBusy || draft.conflicting.value"
          >
            <component
              :is="sendsOnSave ? Send : Check"
              :size="sendsOnSave ? 16 : 17"
              aria-hidden="true"
            />{{ repeats.length ? 'Ajouter ' + (repeats.length + 1) + ' ' + (kind === 'lesson' ? 'cours' : 'événements') : sendsOnSave ? 'Enregistrer et envoyer' : 'Enregistrer' }}
          </Button>
          <Button
            v-if="canPublish && !sendsOnSave"
            type="submit"
            value="publish"
            variant="outlined"
            :disabled="working || fileBusy || draft.conflicting.value"
          >
            <Send
              :size="16"
              aria-hidden="true"
            /><span>Enregistrer et envoyer vers PRONOTE</span>
          </Button>
        </div>
      </div>
      <ActionFeedback
        :message="message"
        failed
      />
      <a
        v-if="school"
        class="school-source"
        :href="school.href"
        target="_blank"
        rel="noopener noreferrer"
      >PRONOTE, {{ school.host }} ↗</a>
    </form>
  </component>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

// Beside the week, the editor reads as the open page of the journal.
.inline-entry {
  display: grid;
  align-content: start;
  gap: var(--space-5);
  min-width: 0;
  padding: clamp(var(--space-4), 2vw, var(--space-6));
  border: 1px solid var(--line);
  border-radius: var(--radius-lg);
  background: var(--page);
}

.inline-head {
  position: relative;
  display: grid;
  gap: var(--space-1);
  padding-bottom: var(--space-4);
  padding-inline-end: var(--space-6);
  border-bottom: 1px solid var(--line);

  // The same caramel ribbon marks the selected day in the week.
  &::after {
    content: '';
    position: absolute;
    top: calc(-1 * clamp(var(--space-4), 2vw, var(--space-6)));
    right: 0;
    width: 12px;
    height: 2.4rem;
    background: var(--caramel);
    clip-path: polygon(0 0, 100% 0, 100% 100%, 50% 80%, 0 100%);
  }

  h2 {
    margin: 0;
    font: 400 var(--text-2xl) var(--serif);
    color: var(--espresso);
    overflow-wrap: anywhere;
  }

  p {
    margin: 0;
  }
}

.inline-kicker {
  color: var(--roast);
  font-size: var(--text-sm);
  font-weight: var(--weight-semibold);
}

.inline-when {
  color: var(--muted);
  font-size: var(--text-md);
}

.send-on-save {
  margin-inline-end: auto;
  color: var(--muted);
  font-size: var(--text-md);
  cursor: pointer;
}

.visibility-rule {
  grid-column: 1 / -1;

  small {
    display: block;
    margin-top: var(--space-1);
    color: var(--muted);
  }
}

.event-fields {
  display: grid;
  gap: var(--space-3);
}

.entry-form {
  gap: var(--space-5);

  > .seg {
    width: 100%;
  }

  > .seg :deep(button) {
    flex: 1;
  }
}

.event-details {
  border-top: 1px solid var(--line);

  summary {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    cursor: pointer;
    padding: var(--space-4) 0;
    font-weight: var(--weight-semibold);
  }

  .event-fields {
    padding-bottom: var(--space-2);
  }
}

.when-fields {
  display: grid;
  gap: var(--space-3);
  margin: 0;
  padding: 0;
  border: 0;
  min-width: 0;
}

.lesson-content {
  display: grid;
  gap: var(--space-3);
  padding-top: var(--space-4);
  border-top: 1px solid var(--line);
}

.lesson-block + .lesson-block {
  padding-top: var(--space-4);
  border-top: 1px solid var(--line);
}

.add-content {
  justify-self: start;
}

.form-section {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  margin: 0;
  font-family: var(--serif);
  font-size: var(--text-lg);
  font-weight: var(--weight-regular);
  color: var(--espresso);
}

.timetable-source {
  background: var(--paper);
  border-radius: var(--radius-md);
  padding: var(--space-4);

  strong {
    font-size: var(--text-lg);
  }

  small {
    color: var(--muted);
  }
}

.timetable-facts {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));

  @media (width > #{$compact}) {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }

  gap: var(--space-3) var(--space-5);
  margin: var(--space-3) 0 0;

  dt {
    color: var(--muted);
    font-size: var(--text-md);
  }

  dd {
    margin: .15rem 0 0;
    color: var(--ink);
    overflow-wrap: anywhere;
  }
}

.save-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: flex-end;
  gap: var(--space-2);
  margin-inline-start: auto;

  .button {
    max-width: 100%;
    white-space: normal;
    text-align: center;
  }

  svg {
    flex: none;
  }
}

.school-source {
  justify-self: end;
  color: var(--muted);
  font-size: var(--text-sm);
  overflow-wrap: anywhere;
}
</style>
