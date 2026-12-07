<script setup lang="ts">
import { type LessonLibrary, type LibraryEdit, updateDraftReferences } from '#shared/document-library'
import type { EntryDraftSnapshot } from '~/composables/useEntryDraft'
import type { JournalBlock } from '#shared/journal-blocks'
import { documentFor, documentText, plainDocument, type TextOp } from '#shared/lesson-document'
import { archiveFiles } from '#shared/notebook-archive'
import { clearEventClipboard, copiedEvent, copyEvent, currentEventCopy } from '~/utils/event-clipboard'
import { eventContent, type EventClipboardAction } from '~/utils/event-content'
import { clearDraftFiles, copiedDraftFiles, pasteDraftFiles, uploadDraftFiles } from '~/utils/lesson-files'
import { hasPronoteTimetable, timetableNotice } from '#shared/planner'
import { journalIsReadOnly } from '#shared/teacher-journal'
import { commonLessonCategories, lessonCategoryKey } from '#shared/lesson-categories'
import { assignmentsOf, homeworkText } from '#shared/assignments'
import { CalendarClock, Check, Copy, NotebookPen, Plus, Repeat, Send, Trash2 } from '@lucide/vue'
import type { ItemData, PlannerItem } from '~/composables/useWorkspace'
import { errorText, formatDate, kindNames, localInput } from '~/utils/planner'
import { copyOfEntry, defaultRepeatEnd, repeatedEntries } from '~/utils/repeat'
import { holidayAt } from '#shared/school-holidays'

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
}>()
const emit = defineEmits<{ review: [resume?: 'save' | 'publish'], close: [], saved: [string], exchange: [string], deleted: [string], duplicate: [ItemData] }>()
const { notebookSession, save, saveMany, remove, items, mode, email, accountRequest, setLessonTypeHidden, acknowledgeError } = useWorkspace()
const { ask } = useAsk()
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
    reminder: data.reminderMinutes ?? undefined,
    assignments: assignmentsOf(data).map(row => ({ ...row, attachments: row.attachments || [] }))
  }
}
const fields = reactive(entryFields(original.value))
const libraryCourses = computed(() => items.value.filter(row => row.data.kind === 'course'))
const selectedCourse = computed(() => libraryCourses.value.find(row => row.id === fields.courseId)?.data)
const {
  kind, title, group, location, start, end, primaryId, primaryCategory, lessonTitle, content, contentOps,
  attachments, todos, hidden, reminder, assignments
} = toRefs(fields)
// A recovered council draft selects the same option as a newly created event.
const formKind = computed(() => kind.value === 'council' ? 'meeting' : kind.value)
const editorVersion = ref(0)
const readOnlyJournal = computed(() => journalIsReadOnly(original.value.journalAccess))
// Saving first, then sending the journal is only possible for a lesson linked to a school and stored in the account.
const canPublish = computed(() => !!props.item?.data.schoolId && kind.value === 'lesson' && mode.value === 'account' && !readOnlyJournal.value)
const observedCategories = computed(() => original.value.lessonCategories ?? [])
const categoryDrafts = reactive(new Map(Object.entries(original.value.categoryDrafts || {})))
const categoryOptions = computed(() => [...new Set<string>([
  ...(original.value.categoryOptions?.length ? original.value.categoryOptions : commonLessonCategories),
  ...observedCategories.value.map(b => b.name).filter(name => name !== 'Aucune')
])])
const primaryBlock = reactive({ id: primaryId, title: lessonTitle, ops: contentOps, attachments, plannedCategory: primaryCategory })
type BlockRow = { key: string, block: JournalBlock, legacyKey?: string }
// Calendar imports can have a single combined body and several observed PRONOTE types.
const combinedBody = computed(() => !original.value.nativeJournalRead && !original.value.additionalContents && !original.value.contentId && !original.value.plannedCategory)
/** Match an older block without a provider ID to its observed type. */
function legacyKey(block: JournalBlock, index: number) {
  if (block.id || block.plannedCategory || original.value.nativeJournalRead) return
  const category = observedCategories.value[index]
  if (category && (category.title === block.title || (combinedBody.value && index === 0))) return category.key
}
const primaryLegacyKey = ref(legacyKey(primaryBlock, 0))
function blockRows(blocks: JournalBlock[], previous: BlockRow[] = []): BlockRow[] {
  return blocks.map((block, i) => {
    const row = previous[i]
    return {
      key: row && (!row.block.id || row.block.id === block.id) ? row.key : crypto.randomUUID(),
      block, legacyKey: legacyKey(block, i + 1)
    }
  })
}
const extraBlocks = ref(blockRows(original.value.additionalContents || []))
const contentRows = computed(() => [
  { key: 'primary', block: primaryBlock, legacyKey: primaryLegacyKey.value }, ...extraBlocks.value
].map((row, i) => {
  const key = row.block.id ? lessonCategoryKey(row.block.id) : row.legacyKey
  const combined = combinedBody.value && i === 0 && key === observedCategories.value[0]?.key && observedCategories.value.length > 1
  const keys = combined ? observedCategories.value.map(b => b.key) : [key]
  const categories = keys.map((categoryKey, j) => {
    const matches = categoryKey ? observedCategories.value.filter(b => b.key === categoryKey) : []
    const name = matches[0]?.name || ''
    const legacy = i === 0 && observedCategories.value.length <= 1 ? categoryDrafts.get('single') : undefined
    const selected = readOnlyJournal.value ? name : (categoryKey && categoryDrafts.get(categoryKey)) || row.block.plannedCategory || legacy || name
    const label = combined
      ? 'Type du contenu ' + (j + 1) + (matches[0]?.title ? ' · ' + matches[0].title : '')
      : extraBlocks.value.length ? 'Type du contenu ' + (i + 1) : 'Type de contenu'
    return { key: categoryKey, label, name, selected, ambiguous: matches.length > 1 }
  })
  return { ...row, categoryKey: key, categories }
}))
/** Store a type against its existing provider key or alongside a new block. */
function setCategory(index: number, category: { key?: string, name: string }, event: Event) {
  const value = (event.target as HTMLSelectElement).value
  if ((index === 0 && observedCategories.value.length <= 1) || categoryDrafts.get('single') === value) categoryDrafts.delete('single')
  if (category.key) {
    if (!value || value === category.name) categoryDrafts.delete(category.key)
    else categoryDrafts.set(category.key, value)
  }
  else contentRows.value[index]!.block.plannedCategory = value || undefined
}
function addBlock() {
  extraBlocks.value.push({
    key: crypto.randomUUID(),
    block: {
      title: '',
      ops: plainDocument(''),
      attachments: []
    }
  })
}
/** Promote the next block when the primary block is removed. */
function removeBlock(index: number) {
  if (!extraBlocks.value.length) return
  const removed = contentRows.value[index]!
  if (removed.categoryKey) categoryDrafts.delete(removed.categoryKey)
  if (index > 0) {
    extraBlocks.value.splice(index - 1, 1)
    return
  }
  categoryDrafts.delete('single')
  const next = extraBlocks.value.shift()!
  primaryLegacyKey.value = next.legacyKey
  primaryId.value = next.block.id
  primaryCategory.value = next.block.plannedCategory
  lessonTitle.value = next.block.title
  setContent(documentText(next.block.ops), next.block.ops)
  attachments.value = next.block.attachments
  editorVersion.value++
}
const hiddenByRule = computed(() => items.value.find(row => row.id === props.item?.id)?.hiddenByRule === true)
const pendingRule = ref<boolean>()
async function changeVisibilityRule(event: Event) {
  if (!props.item || pendingRule.value !== undefined) return
  pendingRule.value = (event.target as HTMLInputElement).checked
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
function setBlockText(index: number, text: string, ops: TextOp[]) {
  if (index === 0) setContent(text, ops)
  else extraBlocks.value[index - 1]!.block.ops = ops
}
function setContent(text: string, ops: TextOp[]) {
  content.value = text
  contentOps.value = ops
}
const todoInput = ref('')
const scheduled = computed(() => ['lesson', 'meeting', 'council'].includes(kind.value))
// Weeks between two repeated occurrences. 0 creates a single entry.
const repeatEvery = ref(0)
const repeatUntil = ref(defaultRepeatEnd(props.day))
const canRepeat = computed(() => !props.item && scheduled.value)
const { zone: holidayZone, zones: holidayZones, holidays, status: holidayStatus } = useSchoolHolidays()
const avoidHolidays = ref(true)
const repeatBase = computed(() => canRepeat.value && repeatEvery.value && start.value && end.value
  ? { kind: kind.value, title: title.value, start: start.value, end: end.value }
  : undefined)
const allRepeats = computed(() => repeatBase.value ? repeatedEntries(repeatBase.value, repeatEvery.value, repeatUntil.value) : [])
// Occurrences after the first one that fall during the selected zone's holidays.
const clashes = computed(() => allRepeats.value.flatMap((entry) => {
  const holiday = holidayAt(entry.start!, holidays.value)
  return holiday ? [holiday.name] : []
}))
const clashNames = computed(() => [...new Set(clashes.value)].join(', '))
const repeats = computed(() => repeatBase.value && avoidHolidays.value && clashes.value.length
  ? repeatedEntries(repeatBase.value, repeatEvery.value, repeatUntil.value, date => !!holidayAt(date, holidays.value))
  : allRepeats.value)
const working = ref(false)
const message = ref('')
const owner = mode.value === 'account' ? email.value : 'local'
const creationSlot = (props.initialKind === 'note' || props.initialKind === 'task' ? props.initialKind : props.initialKind + ':' + localInput(props.day).slice(0, 10))
  + (props.template ? ':copy' : '')
const draftKey = entryDraftPrefix(owner) + (props.item?.id || creationSlot)
const draft = useEntryDraft(draftKey, reactive({
  courseId: toRef(fields, 'courseId'), kind, title, group, location, start, end, reminder, content, contentOps, lessonTitle,
  primaryId, primaryCategory, primaryLegacyKey, attachments, todos, todoInput, hidden,
  // Focusing a new, empty homework row is not an edit to the saved lesson.
  assignments: computed({
    get: () => assignments.value.filter(row => row.id || row.text.trim() || row.due || row.attachments.length),
    set: (rows: typeof assignments.value) => { assignments.value = rows }
  }),
  categories: computed({
    get: () => Object.fromEntries(categoryDrafts),
    set: (values: Record<string, string>) => {
      categoryDrafts.clear()
      for (const [key, value] of Object.entries(values)) categoryDrafts.set(key, value)
    }
  }),
  blocks: computed({
    get: () => extraBlocks.value.map(entry => entry.block),
    set: (blocks: JournalBlock[]) => { extraBlocks.value = blockRows(blocks) }
  })
}), props.item?.id, () => mode.value === 'local' ? owner === 'local' : mode.value === 'account' && email.value === owner, props.transferredDraft)
// The parent only supplies a newer item in place while this form has no pending edits.
watch(() => props.item, () => {
  const data = original.value
  Object.assign(fields, entryFields(data))
  categoryDrafts.clear()
  for (const [key, name] of Object.entries(data.categoryDrafts ?? {})) categoryDrafts.set(key, name)
  primaryLegacyKey.value = legacyKey(primaryBlock, 0)
  extraBlocks.value = blockRows(data.additionalContents ?? [], extraBlocks.value)
  draft.resetBaseline()
})
// Keep an active editor and its file operations mounted when a newer revision arrives.
const composing = ref(false)
defineExpose({
  hasActiveDraft: () => composing.value || draft.dirty.value || fileBusy.value || working.value || pendingRule.value !== undefined || !!props.addHomework,
  snapshot: draft.snapshot
})
// After opening the saved or recovered entry, the native disclosure belongs to the user.
const initiallyOpenReminder = reminder.value != null || hidden.value || props.item?.hiddenByRule === true
const filePrefix = owner === 'local' ? undefined : entryDraftPrefix(owner) + draft.id + '/'
const clipboardNotice = ref('')
const clipboardDisabled = computed(() => working.value || fileBusy.value || draft.conflicting.value)

// Keep the catalogue within the open lesson. Content and homework pickers share a single on-demand read.
let libraryRequest: Promise<LessonLibrary> | undefined
const loadLibrary = mode.value === 'account' && props.item?.data.schoolId ? readLibrary : undefined
function readLibrary(edit?: LibraryEdit): Promise<LessonLibrary> {
  if (edit) return changeLibrary(edit)
  libraryRequest ??= accountRequest<LessonLibrary>('integrations/teacher', 'POST', { action: 'library', itemId: props.item!.id })
    .catch((error: unknown) => {
      libraryRequest = undefined
      throw error
    })
  return libraryRequest
}
async function changeLibrary(edit: LibraryEdit) {
  trackTransfer(true)
  try {
    const { check } = notebookSession()
    const before = await readLibrary()
    check()
    const library = await accountRequest<LessonLibrary>('integrations/teacher', 'POST', { action: 'library', itemId: props.item!.id, edit })
    check()
    if (!library.confirmation) {
      for (const files of [attachments.value, ...extraBlocks.value.map(b => b.block.attachments), ...assignments.value.map(a => a.attachments)])
        updateDraftReferences(files, edit, before.attached)
      libraryRequest = Promise.resolve(library)
    }
    return library
  }
  catch (error) {
    libraryRequest = undefined
    throw error
  }
  finally { trackTransfer(false) }
}
/** Copy the visible draft, including formatted blocks and homework, independently of the event's schedule. */
async function copyContent() {
  if (clipboardDisabled.value) return
  // Use the visible selection, including unsaved edits. A combined legacy body may have several distinct types.
  const blocks = contentRows.value.map(({ block, categories }) => {
    const types = new Set(categories.map(category => category.selected))
    return { ...block, plannedCategory: types.size === 1 ? categories[0]?.selected || undefined : undefined }
  })
  const entry = {
    kind: kind.value,
    schoolId: original.value.schoolId,
    plannedCategory: blocks[0]?.plannedCategory,
    title: title.value,
    lessonTitle: kind.value === 'lesson' ? lessonTitle.value : '',
    content: content.value,
    contentOps: contentOps.value,
    attachments: attachments.value,
    additionalContents: blocks.slice(1),
    assignments: assignments.value
  }
  clearEventClipboard()
  trackTransfer(true)
  try {
    const { check } = notebookSession()
    let snapshot = eventContent(entry)
    if (snapshot.omitted && loadLibrary) {
      // Old calendar imports kept only the name. Resolve it against this lesson's own documents.
      const library = await loadLibrary().catch(() => undefined)
      check()
      snapshot = eventContent(entry, library?.attached)
    }
    if (!snapshot.notes) {
      clipboardNotice.value = snapshot.omitted ? 'Aucun document réutilisable dans la bibliothèque PRONOTE.' : 'Aucun contenu à copier.'
      return
    }
    const files = copiedDraftFiles(filePrefix, archiveFiles([{ id: draft.id, data: entry }]))
    const copied = await copyEvent(snapshot, files)
    check()
    if (!copied) return
    clipboardNotice.value = snapshot.omitted
      ? 'Contenu copié. Certains documents PRONOTE n’ont pas pu être identifiés et ont été omis.'
      : 'Contenu copié. Vous pouvez le coller dans un autre événement.'
    if (contentRows.value.some(row => new Set(row.categories.map(c => c.selected)).size > 1))
      clipboardNotice.value += ' Le texte groupé a été copié sans type, car PRONOTE lui en associe plusieurs.'
    return true
  }
  catch (issue) { clipboardNotice.value = errorText(issue) }
  finally { trackTransfer(false) }
}

/** Apply a copy to the open draft. Publishing remains an explicit teacher action. */
async function pasteContent(replace = false, course?: ItemData) {
  if ((!course && !copiedEvent.value) || clipboardDisabled.value || (kind.value === 'lesson' && readOnlyJournal.value)) return
  trackTransfer(true)
  try {
    const { check } = notebookSession()
    const clip = course ? { content: eventContent({ ...course, kind: 'lesson' }), files: new Map<string, Blob>() } : await currentEventCopy()
    check()
    if (!clip) return
    const snapshot = structuredClone(clip.content)
    if (kind.value === 'lesson') {
      const documents = [...snapshot.blocks, ...snapshot.assignments].flatMap(part => part.attachments || [])
      if (snapshot.schoolId !== original.value.schoolId) {
        if (documents.some(file => file.providerName)) throw new Error('Collez ces documents PRONOTE dans une séance du même établissement.')
        for (const link of documents) delete link.libraryId
      }
      if (filePrefix && clip.files.size) await pasteDraftFiles(filePrefix, clip.files)
      check()
      const empty = !extraBlocks.value.length && !lessonTitle.value.trim() && !content.value.trim() && !attachments.value.length
        && !contentRows.value[0]!.categories.some(category => category.selected && category.selected !== 'Aucune')
      if (replace || (empty && snapshot.blocks.length)) {
        const previous = contentRows.value
        categoryDrafts.clear()
        const blocks = snapshot.blocks.map((block, i) => {
          const prior = previous[i]
          if (!prior?.block.id) return block
          const category = prior.categories[0]!
          // An untyped copy gets a fresh unassigned block if the existing one has a type.
          if ((!block.plannedCategory || block.plannedCategory === 'Aucune') && category.name && category.name !== 'Aucune') return block
          if (category.key) {
            if (block.plannedCategory && block.plannedCategory !== category.name)
              categoryDrafts.set(category.key, block.plannedCategory)
          }
          return { ...block, id: prior.block.id, plannedCategory: undefined }
        })
        const first = blocks.shift()
        primaryLegacyKey.value = undefined
        primaryId.value = first?.id
        primaryCategory.value = first?.plannedCategory
        lessonTitle.value = first?.title || ''
        setContent(first ? documentText(first.ops) : '', first?.ops ?? plainDocument(''))
        attachments.value = first?.attachments ?? []
        editorVersion.value++
        extraBlocks.value = blocks.map(block => ({ key: crypto.randomUUID(), block }))
      }
      else extraBlocks.value.push(...snapshot.blocks.map(block => ({ key: crypto.randomUUID(), block })))
      const work = snapshot.assignments.map(row => ({ ...row, attachments: row.attachments || [] }))
      if (replace) assignments.value = work
      else assignments.value.push(...work)
    }
    else content.value = replace ? snapshot.notes : [content.value, snapshot.notes].filter(Boolean).join('\n\n')
    clipboardNotice.value = replace ? 'Contenu remplacé dans le brouillon.' : 'Contenu ajouté au brouillon.'
  }
  catch (issue) { clipboardNotice.value = errorText(issue) }
  finally { trackTransfer(false) }
}
// A context-menu action uses the same recovered draft and PRONOTE read as opening the lesson.
const copyingFromAgenda = ref(props.clipboardAction === 'copy' && !draft.conflicting.value)
onMounted(async () => {
  if (!props.clipboardAction || draft.conflicting.value) return
  if (props.clipboardAction === 'copy') {
    if (await copyContent()) {
      emit('saved', clipboardNotice.value)
      emit('close')
    }
    else copyingFromAgenda.value = false
  }
  else await pasteContent(props.clipboardAction === 'replace')
})
function finishDraft() {
  draft.finish()
  if (filePrefix) void clearDraftFiles(filePrefix).catch(() => {})
}
async function closeEditor() {
  if (!working.value && !fileBusy.value && pendingRule.value === undefined && await draft.guard()) emit('close')
}
async function discardDraft() {
  if (working.value || fileBusy.value) return
  if (!await ask({ title: 'Abandonner le brouillon ?', message: 'Les modifications non enregistrées de cette fiche seront perdues.', confirm: 'Abandonner', danger: true })) return
  finishDraft()
  emit('close')
}
function resolveDraft(restore: boolean) {
  draft.resolve(restore)
  editorVersion.value++
  if (restore && props.resumeSave) void persist(false, props.resumeSave === 'publish')
}
// A save interrupted by a newer revision continues on it, unless both versions changed the same field.
onMounted(() => {
  if (props.resumeSave && !draft.conflicting.value) void persist(false, props.resumeSave === 'publish')
})
const lastLesson = computed(() => {
  if (kind.value !== 'lesson' || !group.value.trim() || !start.value) return undefined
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
  if (value && scheduled.value)
    end.value = localInput(new Date(Date.parse(value) + Math.max(60000, duration)))
}
async function persist(deleting = false, exchange = false) {
  if (working.value || fileBusy.value || pendingRule.value !== undefined || draft.conflicting.value) return
  if (props.updated) {
    // Save on the updated revision rather than overwrite it. Deleting still asks to review it first.
    emit('review', deleting ? undefined : exchange ? 'publish' : 'save')
    return
  }
  message.value = ''
  if (!deleting && !title.value.trim()) {
    message.value = 'Indiquez un titre.'
    return
  }
  if (
    !deleting && !linkedTimetable.value
    && scheduled.value
    && (!start.value || !end.value || Date.parse(end.value) <= Date.parse(start.value))
  ) {
    message.value = 'La fin doit suivre le début.'
    return
  }
  if (!deleting && canRepeat.value && repeatEvery.value && !repeats.value.length) {
    message.value = 'Choisissez une date de fin de répétition après le premier cours.'
    return
  }
  if (!deleting && todoInput.value.trim()) addTodo()
  working.value = true
  try {
    if (deleting && props.item) await remove(props.item.id, props.item.revision)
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
      else data.content = content.value.trim()
      if (kind.value === 'lesson' && !readOnlyJournal.value) {
        data.contentId = primaryId.value
        data.plannedCategory = primaryCategory.value
        data.content = content.value
        data.contentOps = contentOps.value
        data.categoryDrafts = Object.fromEntries(categoryDrafts)
        data.lessonTitle = lessonTitle.value.trim()
        data.attachments = attachments.value
        if (original.value.additionalContents || extraBlocks.value.length) data.additionalContents = extraBlocks.value.map(b => b.block)
        data.assignments = assignments.value
          .map(row => ({ ...row, text: row.text.trim() }))
          .filter(row => row.text || row.attachments.length)
        data.homework = homeworkText(data.assignments)
      }
      if (filePrefix) {
        const check = () => {
          if (owner !== email.value || mode.value !== 'account') throw Error('Le carnet ouvert a changé.')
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
        return
      }
    }
    finishDraft()
    if (deleting) emit('deleted', props.item!.id)
    else emit('saved', repeats.value.length ? (repeats.value.length + 1) + ' ' + (kind.value === 'lesson' ? 'cours ajoutés' : 'événements ajoutés') + ' à l’agenda.' : 'Modifications enregistrées.')
    emit('close')
  }
  catch (err) {
    message.value = errorText(err)
  }
  finally {
    working.value = false
  }
}
</script>

<template>
  <LatteDialog
    wide
    :visible="!copyingFromAgenda"
    :title="
      item
        ? kindNames[kind]
        : template
          ? 'Copie de « ' + template.title + ' »'
          : scheduled
            ? 'Ajouter à l’agenda'
            : {
              ...kindNames,
              lesson: 'Nouveau cours',
              meeting: 'Nouvel événement',
              task: 'Nouvelle tâche',
              note: 'Nouvelle note',
              board: 'Nouvel écran',
              link: 'Nouveau lien',
              lessonVisibility: kindNames.lessonVisibility,
            }[formKind]
    "
    @update:visible="closeEditor"
  >
    <form
      class="entry-form"
      @compositionstart="composing = true"
      @compositionend="composing = false"
      @submit.prevent="persist(false, ($event as SubmitEvent).submitter?.getAttribute('value') === 'publish')"
    >
      <div
        v-if="updated"
        class="source-info"
        role="status"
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
      </div>
      <div
        v-if="draft.conflicting.value"
        class="source-info"
        role="alert"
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
      </div>
      <Message
        v-else-if="draft.unavailable.value && draft.dirty.value"
        severity="error"
      >
        Le navigateur ne peut pas conserver le brouillon. Gardez cette fiche ouverte jusqu’à son enregistrement.
      </Message>
      <p
        v-else-if="draft.restored.value"
        class="source-info"
        role="status"
      >
        Votre brouillon a été repris sur cet appareil.
      </p>
      <div
        v-if="notice && !(readOnlyJournal && reconnectPortal)"
        role="status"
        class="source-info"
      >
        <p>{{ notice }}</p>
        <TeacherReconnect
          v-if="reconnectPortal && !readOnlyJournal"
          :portal="reconnectPortal"
        />
      </div>
      <div
        v-if="scheduled && !item"
        class="seg"
        role="group"
        aria-label="Type d’entrée"
      >
        <button
          v-for="type in ['lesson', 'meeting'] as const"
          :key="type"
          type="button"
          :class="{ selected: formKind === type }"
          :aria-pressed="formKind === type"
          @click="kind = type"
        >
          {{ kindNames[type] }}
        </button>
      </div>
      <p
        v-if="timetableNotice(original)"
        class="source-info"
      >
        <strong v-if="original.sourceStatus === 'absent'">Cours absent du dernier calendrier PRONOTE. Vérifiez la séance.</strong>
        <strong v-else>{{ timetableNotice(original) }}</strong>
      </p>
      <label v-if="kind === 'lesson' && libraryCourses.length">Fiche dans Mes séances
        <select v-model="fields.courseId">
          <option value="">Aucune fiche liée</option>
          <option
            v-for="course in libraryCourses"
            :key="course.id"
            :value="course.id"
          >
            {{ course.data.title }}
          </option>
        </select>
      </label>
      <Button
        v-if="selectedCourse && kind === 'lesson' && !readOnlyJournal"
        type="button"
        variant="link"
        :disabled="clipboardDisabled"
        @click="pasteContent(false, selectedCourse)"
      >
        <Plus :size="15" />Ajouter le contenu de la fiche au cahier
      </Button>
      <div
        v-if="linkedTimetable"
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
            <label>{{ kind === 'task' ? 'Échéance (facultative)' : 'Début' }}
              <input
                type="datetime-local"
                :value="start"
                :required="scheduled"
                @input="startChanged(($event.target as HTMLInputElement).value)"
              >
            </label>
            <label v-if="scheduled">Fin<input
              v-model="end"
              type="datetime-local"
              required
            ></label>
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
          <div
            v-if="canRepeat"
            class="repeat-row"
          >
            <label><span class="label-with-icon"><Repeat
              :size="15"
              aria-hidden="true"
            />Répétition</span><select v-model.number="repeatEvery">
              <option :value="0">Une seule fois</option>
              <option :value="1">Chaque semaine</option>
              <option :value="2">Une semaine sur deux</option>
            </select></label>
            <label v-if="repeatEvery">Jusqu’au<input
              v-model="repeatUntil"
              type="date"
              required
              :min="start.slice(0, 10)"
            ></label>
            <label v-if="repeatEvery">Vacances scolaires<select v-model="holidayZone">
              <option value="">Ne pas en tenir compte</option>
              <option
                v-for="name in holidayZones"
                :key="name"
                :value="name"
              >{{ name }}</option>
            </select></label>
            <label
              v-if="repeatEvery && clashes.length"
              class="check-label avoid-holidays"
            ><input
              v-model="avoidHolidays"
              type="checkbox"
            > Ne pas créer {{ clashes.length > 1 ? 'les ' + clashes.length : 'celui' }} qui {{ clashes.length > 1 ? 'tombent' : 'tombe' }} pendant les vacances</label>
            <p
              v-if="repeatEvery"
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
                <template v-else-if="holidayStatus === 'loading'">
                  Lecture du calendrier des vacances…
                </template>
                <template v-else-if="holidayStatus === 'error'">
                  Le calendrier des vacances est indisponible. Vérifiez les semaines de vacances après l’ajout.
                </template>
                <template v-else-if="!holidayZone">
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
        <p
          v-if="readOnlyJournal"
          class="source-info"
        >
          La saisie est indisponible dans PRONOTE pour ce créneau. Vous pouvez modifier votre pense-bête et votre rappel.
        </p>
        <p v-if="!readOnlyJournal && observedCategories.length > 1 && categoryDrafts.get('single')">
          Vous aviez préparé le type « {{ categoryDrafts.get('single') }} ». Choisissez le contenu auquel il s’applique.
        </p>
        <section
          v-for="(row, i) in contentRows"
          :key="row.key"
          class="content-block"
          :aria-label="'Contenu ' + (i + 1)"
        >
          <div class="content-fields">
            <label>{{ extraBlocks.length ? 'Titre du contenu ' + (i + 1) : 'Titre de la séance' }}<InputText
              v-model="row.block.title"
              :readonly="readOnlyJournal"
              maxlength="1000"
              :placeholder="readOnlyJournal ? 'Non renseigné' : 'Ex. Triangles et constructions'"
            /></label>
            <label
              v-for="(category, j) in row.categories"
              :key="j"
            >{{ category.label }}
              <select
                :value="category.selected"
                :disabled="readOnlyJournal || category.ambiguous"
                @change="setCategory(i, category, $event)"
              >
                <option
                  v-if="!category.name"
                  value=""
                >{{ readOnlyJournal ? 'Non renseigné' : 'Choisir un type' }}</option>
                <option
                  v-for="name in [...new Set([...categoryOptions, category.name, category.selected].filter(Boolean))]"
                  :key="name"
                  :value="name"
                >{{ name }}</option>
              </select>
            </label>
          </div>
          <LessonContentEditor
            :key="readOnlyJournal ? 'locked' : i === 0 ? editorVersion : row.key"
            :label="extraBlocks.length ? 'Texte du contenu ' + (i + 1) : 'Contenu de la séance'"
            :read-only="readOnlyJournal"
            :initial="row.block.ops"
            :revision="item?.revision"
            @change="(text, ops) => setBlockText(i, text, ops)"
          />
          <LessonAttachments
            v-model="row.block.attachments"
            :read-only="readOnlyJournal"
            :item-id="item?.id"
            :draft-prefix="filePrefix"
            :load-library="loadLibrary"
            @busy="trackTransfer"
          />
          <Button
            v-if="extraBlocks.length && !readOnlyJournal"
            type="button"
            severity="danger"
            variant="link"
            :disabled="fileBusy"
            @click="removeBlock(i)"
          >
            <Trash2
              :size="15"
              aria-hidden="true"
            />Retirer ce contenu
          </Button>
        </section>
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
          ><input
            v-model="hidden"
            type="checkbox"
          > Masquer ce cours de l’agenda</label>
          <label
            v-if="item && kind === 'lesson'"
            class="check-label visibility-rule"
          ><input
            type="checkbox"
            :checked="pendingRule ?? hiddenByRule"
            :disabled="pendingRule !== undefined || working"
            @change="changeVisibilityRule"
          ><span>Masquer tous les cours « {{ item.data.title }} »<small>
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
          <Button
            type="submit"
            :disabled="working || fileBusy || draft.conflicting.value"
          >
            <Check :size="17" />{{ repeats.length ? 'Ajouter ' + (repeats.length + 1) + ' ' + (kind === 'lesson' ? 'cours' : 'événements') : 'Enregistrer' }}
          </Button>
          <Button
            v-if="canPublish"
            type="submit"
            value="publish"
            variant="outlined"
            :disabled="working || fileBusy || draft.conflicting.value"
          >
            <Send
              :size="16"
              aria-hidden="true"
            /><span>Enregistrer et publier dans PRONOTE</span>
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
  </LatteDialog>
</template>

<style scoped lang="scss">
.visibility-rule {
  grid-column: 1 / -1;

  small {
    display: block;
    margin-top: .2rem;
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

  > .seg button {
    flex: 1;
  }
}

@media (width <= 465px) {
  .entry-form {
    > .seg {
      width: auto;
    }

    > .seg button {
      padding: 6px;
    }
  }
}

.event-details {
  border-top: 1px solid var(--line);

  summary {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    cursor: pointer;
    padding: .9rem 0;
    font-weight: 600;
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

.repeat-row {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--space-3) 13px;

  @media (width <= 465px) {
    grid-template-columns: 1fr;
  }
}

.label-with-icon {
  display: inline-flex;
  align-items: center;
  gap: .4rem;
}

.avoid-holidays {
  align-self: end;
  min-height: 42px;
}

.repeat-summary {
  grid-column: 1 / -1;
  margin: 0;
  padding: 10px var(--space-3);
  border-radius: 8px;
  background: var(--panel-tint);
  border: 1px solid var(--line);
  color: var(--muted);
  font-size: .86rem;
  line-height: 1.5;

  &.warning {
    color: var(--crema);
    background: var(--accent-tint);
    border-color: var(--latte);
  }
}

.lesson-content {
  display: grid;
  gap: .85rem;
  padding-top: 1.1rem;
  border-top: 1px solid var(--line);
}

.content-block {
  display: grid;
  gap: var(--space-3);

  & + & {
    padding-top: var(--space-4);
    border-top: 1px solid var(--line);
  }
}

.content-fields {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 15rem), 1fr));
  gap: var(--space-3);

  label {
    min-width: 0;
  }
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
  font-size: 1.25rem;
  font-weight: 400;
  color: var(--espresso);
}

.timetable-source {
  background: var(--paper);
  border-radius: 8px;
  padding: var(--space-4);

  strong {
    font-size: 1.12rem;
  }

  small {
    color: var(--muted);
  }
}

.timetable-facts {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));

  @media (width >= 800px) {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }

  gap: .85rem var(--space-5);
  margin: .8rem 0 0;

  dt {
    color: var(--muted);
    font-size: .85rem;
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
  font-size: .8rem;
  overflow-wrap: anywhere;
}
</style>
