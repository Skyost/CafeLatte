<script setup lang="ts">
import { calendarEntryId, calendarKinds } from '#shared/calendar-export'
import { NuxtLink } from '#components'
import type { EntryDraftSnapshot } from '~/composables/useEntryDraft'
import type { EventClipboardAction } from '~/utils/event-content'
import { clearEventClipboard } from '~/utils/event-clipboard'
import { palette } from '@cafe-latte/shared/palette'
import { isJournalBusy } from '~/utils/api-response'
import { CalendarPlus, Link2, MousePointerClick, Plus, RefreshCw } from '@lucide/vue'
import { journalIsReadOnly } from '#shared/teacher-journal'
import type { ItemData, PlannerItem } from '~/composables/useWorkspace'
import { errorText, type Section, sectionNames, sectionPaths as paths } from '~/utils/planner'

const {
  mode,
  timetableLoaded,
  email,
  items,
  busy,
  error,
  refresh,
  refreshFeed,
  feedConnected,
  readLesson,
  restoreSession,
  checkConnection,
  connectionLost,
  logout,
  save,
  accountRequest
} = useWorkspace()
const selectedDay = ref<Date>(),
  today = ref(new Date()),
  menu = ref(false)
const agenda = useTemplateRef('agenda')
// New entries start on the date shown by the agenda, including its automatic weekend selection.
const day = computed(() => selectedDay.value ?? agenda.value?.day ?? today.value)
const courseLibrary = useTemplateRef('courseLibrary')
const board = useTemplateRef('board')
const savedLinks = ref<{ add: () => void }>()
const { signIn } = useCarnetLinks()
const route = useRoute()
const section = computed<Section>(() => {
  const path = route.path.replace(/\/$/, '').toLowerCase()
  return (Object.keys(paths) as Section[]).find(key => paths[key] === path) || 'agenda'
})
type TeacherSummary = {
  label: string
  schools: {
    portal: string
  }[]
}
const teacher = ref<TeacherSummary>()
const teacherFailed = ref(false)
const teacherRevision = ref(0)
watch([email, mode, section, teacherRevision], async (_, __, onCleanup) => {
  let current = true
  onCleanup(() => {
    current = false
  })
  teacher.value = undefined
  teacherFailed.value = false
  if (mode.value !== 'account' || !['agenda', 'account'].includes(section.value)) {
    return
  }
  try {
    const result = await accountRequest<TeacherSummary>('integrations/teacher')
    if (current) {
      teacher.value = result
    }
  }
  catch {
    if (current) {
      teacherFailed.value = true
    }
  }
}, { immediate: true })
const journalItemId = ref('')
// Lessons saved in the journal editing layout and sent to PRONOTE one after the other, without a dialog.
const sending = ref<string[]>([]), sendRun = ref(0)
const { editing } = useJournalEditing()
const inlineEditing = computed(() => editing.value && section.value === 'agenda')
function showConnections() {
  journalItemId.value = ''
  go('pronote')
}
const editor = ref<{
  item?: PlannerItem
  kind: ItemData['kind']
  day: Date
  template?: ItemData
  addHomework?: boolean
  clipboardAction?: EventClipboardAction
  loading?: boolean
  updated?: PlannerItem
  transferredDraft?: EntryDraftSnapshot
  resumeSave?: 'save' | 'publish'
  reconnectPortal?: string
  notice?: string
}>()
/** Props shared by the dialog and the inline editor. */
const editorProps = (open: NonNullable<typeof editor.value>) => ({
  updated: !!open.updated,
  transferredDraft: open.transferredDraft,
  resumeSave: open.resumeSave,
  notice: open.notice,
  reconnectPortal: open.reconnectPortal,
  item: open.item,
  initialKind: open.kind,
  day: open.day,
  template: open.template,
  addHomework: open.addHomework,
  clipboardAction: open.clipboardAction
})
// Each opening gets a fresh editor, including when a copy replaces the entry being viewed.
const entryForm = useTemplateRef('entryForm')
useEditorFocus(() => !!editor.value && !inlineEditing.value)
const editorRun = ref(0)
watch(editor, () => editorRun.value++)
// The reading dialog only appears once a lesson takes a while to come back from PRONOTE.
const readingShown = ref(false)
watch(() => editor.value?.loading, (loading) => {
  if (!loading) {
    readingShown.value = false
  }
})
// Hovering a lesson signs in to its school ahead of the click, at most once every few minutes.
const prepared = new Map<string, number>()
function prepare(item: PlannerItem) {
  const school = item.data.schoolId
  if (mode.value !== 'account' || item.data.kind !== 'lesson' || !school || Date.now() - (prepared.get(school) ?? 0) < 3 * 60_000) {
    return
  }
  prepared.set(school, Date.now())
  // Without a warm-up, the lesson simply signs in when it opens.
  accountRequest('integrations/teacher', 'POST', { action: 'warm', schoolId: school }).catch(() => undefined)
}
const { notice: feedback, tell, working, dismiss, deleted } = useNotice()
const searching = ref(false)
const visibleItems = computed(() => items.value.filter(i => !i.deleted))
function go(id: Section) {
  void navigateTo(paths[id])
}
watch(section, () => {
  menu.value = false
  dismiss()
  editor.value = undefined
  journalItemId.value = ''
})
function reportIssue(issue: unknown) {
  const text = errorText(issue)
  if (isJournalBusy(issue)) {
    tell(text, 'info')
  }
  else if (text === error.value) {
    dismiss()
  }
  else {
    tell(text, 'error')
  }
}
onUnmounted(dismiss)
// A copy belongs to the open notebook and does not outlive it.
onUnmounted(clearEventClipboard)
function openSearch(event?: KeyboardEvent) {
  if (event && !(event.key.toLowerCase() === 'k' && (event.ctrlKey || event.metaKey))) {
    return
  }
  event?.preventDefault()
  if ((!editor.value || inlineEditing.value) && !journalItemId.value) {
    searching.value = true
  }
}
onMounted(() => window.addEventListener('keydown', openSearch))
onUnmounted(() => window.removeEventListener('keydown', openSearch))
/** Open a search result where it lives: its day in the agenda, its list, or its editor. */
async function reveal(item: PlannerItem) {
  searching.value = false
  const { kind, start } = item.data
  if (kind === 'course') {
    await navigateTo({ path: paths.courses, query: { fiche: item.id } })
    return
  }
  if (kind === 'link') {
    return go('links')
  }
  if (kind === 'board') {
    return go('board')
  }
  const scheduled = ['lesson', 'meeting', 'council'].includes(kind) && start
  if (scheduled) {
    selectedDay.value = new Date(start)
  }
  const target: Section = scheduled ? 'agenda' : section.value === 'agenda' ? 'agenda' : 'notes'
  if (section.value !== target) {
    await navigateTo(paths[target])
    // Changing section closes any editor, so open this one once the new section is shown.
    await nextTick()
  }
  if (section.value === target) {
    await edit(item)
  }
}
function duplicate(data: ItemData) {
  editor.value = { kind: data.kind, day: data.start ? new Date(data.start) : day.value, template: data }
}
watch(
  mode,
  () => {
    if (mode.value === 'loading') {
      return
    }
    journalItemId.value = ''
    editor.value = undefined
    const query = new URLSearchParams(window.location.search)
    if (mode.value === 'signed-out') {
      const evenement = query.get('evenement')
      const destination = section.value !== 'agenda'
        ? { suivant: paths[section.value] }
        : calendarEntryId(evenement) ? { evenement } : {}
      void navigateTo({ path: signIn, query: destination }, { replace: true })
      return
    }
    if (mode.value === 'account' && query.has('subscription') && section.value !== 'account') {
      void navigateTo({ path: paths.account, query: route.query }, { replace: true })
    }
    selectedDay.value = undefined
  },
  { immediate: true }
)
// Wait for every page of the account before resolving a link from an external calendar.
watch([() => route.query.evenement, mode, timetableLoaded], ([id, current, loaded]) => {
  if (section.value !== 'agenda' || !calendarEntryId(id) || !(current === 'local' || (current === 'account' && loaded))) {
    return
  }
  const item = visibleItems.value.find(row => row.id === id && calendarKinds.some(kind => kind === row.data.kind))
  void navigateTo(paths.agenda, { replace: true })
  if (item) {
    void reveal(item)
  }
  else {
    tell('Fiche introuvable. Vérifiez que vous avez ouvert le bon carnet.', 'info')
  }
}, { immediate: true })
let pendingOpen: (() => void) | undefined
/**
 * In the journal editing layout, opening another entry first saves the one being written.
 * Returns true when the caller can open the next one now. Otherwise it opens once the save closes the form.
 */
async function leaveEntry(open: () => void) {
  const form = entryForm.value
  if (!inlineEditing.value || !editor.value || !form?.hasActiveDraft()) {
    return true
  }
  pendingOpen = open
  // A refused save keeps the form and its message on screen.
  if (!await form.submit()) {
    pendingOpen = undefined
  }
  return false
}
/** After a save in the journal editing layout, open the requested entry or the saved version of the same one. */
function closeInline() {
  const open = pendingOpen, id = editor.value?.item?.id
  pendingOpen = undefined
  editor.value = undefined
  const current = id ? visibleItems.value.find(i => i.id === id) : undefined
  if (open) {
    open()
  }
  else if (current) {
    void openEntry(current, false, undefined, false)
  }
}
async function setEditing(on: boolean) {
  const apply = () => {
    editor.value = undefined
    editing.value = on
  }
  if (await leaveEntry(apply)) {
    apply()
  }
}
async function add(kind: ItemData['kind'], when?: Date) {
  dismiss()
  const open = () => {
    editor.value = { kind, day: when ?? day.value }
  }
  if (await leaveEntry(open)) {
    open()
  }
}
async function edit(item: PlannerItem, addHomework = false, clipboardAction?: EventClipboardAction) {
  // Choosing the lesson already open keeps the page as it is.
  if (inlineEditing.value && editor.value?.item?.id === item.id && !addHomework && !clipboardAction) {
    return
  }
  if (await leaveEntry(() => void openEntry(item, addHomework, clipboardAction))) {
    await openEntry(item, addHomework, clipboardAction)
  }
}
async function openEntry(item: PlannerItem, addHomework = false, clipboardAction?: EventClipboardAction, reread = true) {
  const read = reread && mode.value === 'account' && item.data.kind === 'lesson' && !!item.data.schoolId
  const model = {
    kind: item.data.kind,
    addHomework,
    clipboardAction,
    item: JSON.parse(JSON.stringify(item)),
    day: day.value
  }
  // Clipboard commands depend on fresh block identifiers. Ordinary opens can start with the local snapshot.
  const waitForRead = read && !!clipboardAction
  editor.value = { ...model, loading: waitForRead }
  if (!read) {
    return
  }
  const opening = editor.value
  const owner = email.value
  // A quick read opens the editor directly, without flashing the reading dialog first.
  const slow = setTimeout(() => {
    if (waitForRead && editor.value === opening) {
      readingShown.value = true
    }
  }, 400)
  let notice = ''
  let reconnectPortal: string | undefined
  try {
    const result = await readLesson(item.id)
    if (mode.value !== 'account' || email.value !== owner) {
      return
    }
    const stored = items.value.find(i => i.id === item.id) ?? item
    const readOnly = journalIsReadOnly(result.journalAccess ?? stored.data.journalAccess)
    if (!readOnly && result.journalMissing) {
      notice = 'Impossible de vérifier le cahier de cette séance dans PRONOTE. Vous pouvez enregistrer votre préparation dans Café Latte.'
    }
    else if (!readOnly && result.categoryState === 'stale') {
      notice = 'Type relevé lors de la dernière lecture de PRONOTE.'
    }
    else if (!readOnly && result.categoryState === 'rateLimited') {
      notice = 'PRONOTE limite temporairement les connexions. Rouvrez la séance dans quelques minutes pour actualiser son type.'
    }
    else if (!readOnly && result.categoryState === 'unknown') {
      notice = 'Le type de contenu n’a pas pu être relu dans PRONOTE.'
    }
    else if (!readOnly && Object.values(result.fields).some(f => f.state === 'unavailable')) {
      notice = 'Une partie du cahier est indisponible dans PRONOTE.'
    }
  }
  catch (error) {
    reconnectPortal = teacherReconnectPortal(error)
    notice = errorText(error)
  }
  finally {
    clearTimeout(slow)
  }
  if (editor.value !== opening || mode.value !== 'account' || email.value !== owner) {
    return
  }
  const latest = items.value.find(i => i.id === item.id) ?? item
  opening.notice = notice
  opening.reconnectPortal = reconnectPortal
  if (waitForRead || (latest.revision !== item.revision && !entryForm.value?.hasActiveDraft())) {
    // Keep the open dialog, its scroll container and the focused field mounted.
    opening.item = latest
    opening.loading = false
  }
  else if (latest.revision !== item.revision) {
    opening.updated = latest
  }
}

/** Reopen on the updated revision and let the existing field-level draft recovery reconcile edits. */
function reviewUpdate(resumeSave?: 'save' | 'publish') {
  const opening = editor.value
  if (opening?.updated) {
    editor.value = {
      ...opening, item: opening.updated, updated: undefined, transferredDraft: entryForm.value?.snapshot(),
      addHomework: false, clipboardAction: undefined, resumeSave
    }
  }
}
const agendaClipboard = useAgendaClipboard()
/**
 * Copy or paste from the agenda's context menu without opening the entry. The open journal page and
 * an entry with an unsaved draft use their editor, so that the visible version is the one copied or changed.
 */
async function clipboardCommand(item: PlannerItem, action: EventClipboardAction) {
  if (inlineEditing.value && editor.value?.item?.id === item.id && !editor.value.loading && entryForm.value) {
    await entryForm.value.clipboard(action)
    return
  }
  const owner = mode.value === 'account' ? email.value : 'local'
  if (localStorage.getItem(entryDraftPrefix(owner) + item.id)) {
    await edit(item, false, action)
    return
  }
  try {
    const result = action === 'copy' ? await agendaClipboard.copy(item) : await agendaClipboard.paste(item, action, working)
    if (!result) {
      return
    }
    const { undo } = result
    if (action !== 'copy' && action.send) {
      queueSend(item.id)
    }
    tell(result.message, result.severity, undo && {
      label: 'Annuler',
      async run() {
        try {
          await undo()
          tell('Collage annulé.')
        }
        catch (error) { reportIssue(error) }
      }
    })
  }
  catch (error) { reportIssue(error) }
}
/** Send in the background, once per lesson at a time. A lesson saved again during its send is sent again after it. */
function queueSend(id: string) {
  if (!sending.value.slice(1).includes(id)) {
    sending.value.push(id)
  }
}
/** Show the revision written by a send in the open editor, unless the teacher is already changing it. */
function sendFinished() {
  const id = sending.value.shift()
  sendRun.value++
  const open = editor.value
  const latest = id && visibleItems.value.find(i => i.id === id)
  if (!open?.item || !latest || open.item.id !== id || open.loading || latest.revision === open.item.revision) {
    return
  }
  if (entryForm.value?.hasActiveDraft()) {
    open.updated = latest
  }
  else {
    open.item = latest
  }
}
async function toggle(i: PlannerItem, done: boolean) {
  try {
    await save({ ...i.data, done }, i.id, i.revision)
  }
  catch (e) {
    reportIssue(e)
  }
}
async function retryConnection() {
  try {
    await checkConnection()
    tell('Connexion rétablie.')
  }
  catch (e) {
    reportIssue(e)
  }
}
const refreshing = ref(false)
async function reload() {
  if (refreshing.value) {
    return
  }
  refreshing.value = true
  try {
    if (section.value === 'agenda' && feedConnected.value) {
      const result = await refreshFeed(true)
      tell(result.message, result.partial ? 'info' : 'success')
    }
    else {
      await refresh()
      if (section.value === 'account') {
        teacherRevision.value++
      }
      tell('Carnet actualisé.')
    }
  }
  catch (e) {
    reportIssue(e)
  }
  finally {
    refreshing.value = false
  }
}
async function leave() {
  if (board.value && !await board.value.canLeave()) {
    return
  }
  try {
    await logout()
  }
  catch (e) {
    reportIssue(e)
  }
}
useHead({
  title: computed(() =>
    mode.value === 'account' || mode.value === 'local'
      ? sectionNames[section.value] + ' · Café Latte'
      : 'Café Latte'
  ),
  htmlAttrs: {
    lang: 'fr'
  },
  meta: [{ name: 'theme-color', content: palette.light.espresso }]
})
</script>

<template>
  <div
    v-if="mode === 'loading'"
    class="loading"
  >
    <LatteBrand />
    <p role="status">
      Ouverture du carnet…
    </p>
  </div>
  <div
    v-else-if="mode === 'unavailable'"
    class="loading"
  >
    <LatteBrand />
    <LatteMessage
      class="failure"
      severity="error"
    >
      {{ error }}
    </LatteMessage>
    <Button
      variant="outlined"
      @click="restoreSession"
    >
      Réessayer
    </Button>
    <Button
      :to="{ path: signIn, query: { carnet: 'local' } }"
      :as="NuxtLink"
      variant="link"
    >
      Ouvrir le carnet local
    </Button>
  </div>
  <p
    v-else-if="mode === 'signed-out'"
    role="status"
  >
    Ouverture de la connexion…
  </p>
  <div
    v-else
    class="workspace"
    :class="{ reading: editor?.loading }"
    :aria-busy="editor?.loading ? 'true' : undefined"
  >
    <a
      class="skip"
      href="#work-content"
    >Aller au contenu</a>
    <WorkspaceSidebar
      v-model:menu="menu"
      @leave="leave"
      @search="openSearch()"
    />
    <main
      id="work-content"
      class="work-content"
      tabindex="-1"
    >
      <header
        class="page-head"
        :class="{ 'library-head': section === 'courses' }"
      >
        <NotebookHeading
          :section="section"
          :today="today"
        />
        <div class="head-actions">
          <Button
            v-if="mode === 'account'"
            variant="text"
            class="sync"
            :aria-label="
              section === 'agenda' && feedConnected
                ? 'Rafraîchir la liste des cours PRONOTE'
                : 'Actualiser le carnet'
            "
            :title="
              section === 'agenda' && feedConnected
                ? 'Rafraîchir la liste des cours PRONOTE'
                : 'Actualiser le carnet'
            "
            :aria-busy="refreshing"
            :disabled="busy || refreshing"
            @click="reload"
          >
            <template #icon>
              <RefreshCw :size="17" />
            </template>
          </Button><Button
            v-if="section === 'agenda'"
            @click="add('lesson')"
          >
            <Plus :size="17" />Ajouter
          </Button><Button
            v-else-if="section === 'links'"
            @click="savedLinks?.add()"
          >
            <Plus :size="17" />Lien
          </Button>
        </div>
        <div
          v-if="section === 'courses'"
          class="course-creation"
        >
          <Button @click="courseLibrary?.add()">
            <Plus :size="17" />Nouvelle séance
          </Button>
          <Button
            variant="outlined"
            @click="courseLibrary?.addFromAgenda()"
          >
            <CalendarPlus :size="17" />Depuis l’agenda
          </Button>
        </div>
      </header>
      <LatteMessage
        v-if="error && !editor && !feedback"
        severity="error"
      >
        {{ error }}
        <Button
          v-if="connectionLost && mode === 'account'"
          variant="link"
          :disabled="busy"
          @click="retryConnection"
        >
          Vérifier la connexion
        </Button>
      </LatteMessage>
      <Button
        v-if="section === 'agenda' && teacher && !teacher.label"
        variant="outlined"
        class="import-courses"
        @click="showConnections"
      >
        <Link2 :size="16" />Relier mon compte professeur pour importer mes cours
      </Button>
      <AnnualResetNotice v-if="mode === 'account'" />
      <AgendaView
        v-if="section === 'agenda'"
        ref="agenda"
        :selected-day="selectedDay"
        :items="visibleItems"
        :toggle-task="toggle"
        :editing="editing"
        :active-id="editor?.item?.id"
        @select="selectedDay = $event"
        @edit="edit"
        @clipboard="clipboardCommand"
        @prepare="prepare"
        @add="add"
        @notes="go('notes')"
        @editing="setEditing"
      >
        <template #editor>
          <EntryEditor
            v-if="editor && !editor.loading"
            ref="entryForm"
            :key="editorRun"
            inline
            v-bind="editorProps(editor)"
            @review="reviewUpdate"
            @close="closeInline"
            @exchange="queueSend"
            @saved="tell"
            @deleted="deleted('Élément supprimé.', $event)"
            @duplicate="duplicate"
          />
          <div
            v-else
            class="journal-placeholder"
            :aria-busy="editor?.loading ? 'true' : undefined"
          >
            <EmptyFold
              :icon="MousePointerClick"
              large
            />
            <h3>{{ editor?.loading ? 'Lecture de la séance dans PRONOTE…' : 'Choisissez une séance' }}</h3>
            <p v-if="!editor?.loading">
              Son cahier de textes s’ouvre ici. En passant à une autre séance, vos modifications sont enregistrées.
            </p>
          </div>
        </template>
      </AgendaView>
      <CourseLibrary
        v-else-if="section === 'courses'"
        ref="courseLibrary"
      />
      <LibraryView
        v-else-if="section === 'notes'"
        :items="visibleItems"
        :toggle-task="toggle"
        @edit="edit"
        @add="add"
      />
      <ClassBoard
        v-else-if="section === 'board'"
        ref="board"
        @open-lesson="edit"
      />
      <SavedLinks
        v-else-if="section === 'links'"
        ref="savedLinks"
      />
      <PronoteConnections
        v-else-if="section === 'pronote'"
        @open="reveal"
      />
      <AccountOverview
        v-else
        :schools="teacher?.schools"
        :teacher-failed="teacherFailed"
        @leave="leave"
      />
    </main>
    <JournalPublication
      v-if="journalItemId"
      :item-id="journalItemId"
      @close="journalItemId = ''"
    />
    <JournalPublication
      v-else-if="sending.length"
      :key="sendRun"
      quiet
      :item-id="sending[0]!"
      @done="tell"
      @close="sendFinished"
    />
    <LatteDialog
      v-if="editor?.loading && readingShown && !inlineEditing"
      :visible="true"
      title="Cahier de textes"
      @update:visible="editor = undefined"
    >
      <p role="status">
        Lecture de la séance dans PRONOTE…
      </p>
    </LatteDialog>
    <EntryEditor
      v-else-if="editor && !editor.loading && !inlineEditing"
      ref="entryForm"
      :key="editorRun"
      v-bind="editorProps(editor)"
      @review="reviewUpdate"
      @close="editor = undefined"
      @exchange="journalItemId = $event"
      @saved="tell"
      @deleted="deleted('Élément supprimé.', $event)"
      @duplicate="duplicate"
    />
    <SearchDialog
      v-if="searching"
      @close="searching = false"
      @open="reveal"
    />
    <LatteConfirm />
    <WorkspaceToast />
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.workspace {
  display: grid;
  grid-template-columns: 235px minmax(0, 1fr);
  min-height: 100svh;

  // A lesson is being read before its editor opens.
  &.reading {
    cursor: progress;
  }
}

.work-content {
  min-width: 0;
  width: 100%;
  max-width: 1550px;
  margin: 0 auto;
  padding: clamp(25px, 4vw, 65px) clamp(22px, 3.6vw, 65px) 60px;
}

.work-content > :deep(.latte-message),
.import-courses {
  margin-block-end: clamp(var(--space-4), 2vw, var(--space-6));
}

.import-courses svg {
  flex-shrink: 0;
}

.page-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--space-3);
  margin-bottom: var(--space-8);
}

.library-head {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto auto;
}

.course-creation {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
}

.head-actions {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}

@media (prefers-reduced-motion: no-preference) {
  .sync[aria-busy='true'] svg {
    animation: refresh-turn 1s linear infinite;
  }

  @keyframes refresh-turn {
    to {
      transform: rotate(1turn);
    }
  }
}

// Same folded page as the empty agenda day, in the place of the lesson being written.
.journal-placeholder {
  display: grid;
  justify-items: center;
  align-content: center;
  gap: var(--space-3);
  min-height: 22rem;
  padding: var(--space-8) var(--space-6);
  border: 1px dashed var(--line);
  border-radius: var(--radius-lg);
  background: var(--panel-tint);
  color: var(--muted);
  text-align: center;

  h3 {
    margin: 0;
    font: 400 var(--card-title) var(--serif);
    color: var(--espresso);
  }

  p {
    max-width: 30ch;
    margin: 0;
  }
}

@media (width <= #{$xl}) {
  .workspace {
    grid-template-columns: 205px minmax(0, 1fr);
  }

  .work-content {
    padding-inline: var(--space-6);
  }
}

@media (width <= #{$lg}) {
  .workspace {
    grid-template-columns: 185px minmax(0, 1fr);
  }

  .work-content {
    padding-inline: var(--space-5);
  }
}

@media (width <= #{$lg}) {
  .library-head {
    grid-template-columns: minmax(0, 1fr) auto;
  }

  .course-creation {
    grid-column: 1 / -1;
  }
}

@media (width <= #{$xs}) {
  .course-creation > .button {
    flex: 1 1 100%;
  }
}

@media (width <= #{$compact}) {
  .workspace {
    display: block;
  }

  .work-content {
    padding: var(--space-6) var(--space-4) var(--space-10);
  }

  .page-head {
    margin-bottom: var(--space-5);

    h1 {
      font-size: clamp(2.1rem, 7vw, 3rem);
    }
  }

  .head-actions .button,
  .course-creation .button {
    padding: var(--space-2) var(--space-3);
    min-height: 37px;
  }
}

@media (width <= #{$sm}) {
  .page-head {
    align-items: end;
  }

  .head-actions {
    gap: 1px;
  }

  .sync {
    width: 29px;
  }
}

.loading {
  display: grid;
  align-content: center;
  justify-items: center;
  gap: var(--space-5);
  min-height: 100svh;
  padding: var(--space-6);

  .failure {
    width: min(100%, 560px);
  }
}
</style>
