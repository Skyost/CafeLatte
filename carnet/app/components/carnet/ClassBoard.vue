<script setup lang="ts">
import { nextLesson } from '#shared/next-lesson'
import { Check, Grid2X2, Image as ImageIcon, Landmark, Mountain, Move, Orbit, Plus, SlidersHorizontal, Trash2 } from '@lucide/vue'
import { families, icons, labels } from '~/utils/board-widgets'
import type { PlannerItem } from '~/composables/useWorkspace'
import { errorText } from '~/utils/planner'
import {
  type BoardFrame,
  type BoardLayout,
  type BoardMode,
  type BoardPlay,
  type BoardWidget,
  placeWidgets,
  timerSeconds
} from '#shared/board-layout'

type WidgetType = BoardWidget['type']
type Widget = BoardWidget
type Background = NonNullable<BoardLayout['background']>
const emit = defineEmits<{ openLesson: [PlannerItem] }>()
const { items, save, remove, acknowledgeError } = useWorkspace()
const { ask } = useAsk()
const { deleted } = useNotice()
const screens = computed(() => items.value.filter(i => i.data.kind === 'board' && !i.deleted))
const links = computed(() => items.value.filter(i => i.data.kind === 'link' && !i.deleted && i.data.url))
const activeId = ref('')
let newId = ''
const revision = ref(0)
const title = ref('Mon écran')
const columns = ref(2)
const mode = ref<BoardMode>('grid')
const cardOpacity = ref(100)
const showModuleTitles = ref(true)
const snap = ref(true)
const background = ref<Background>('chalk')
const backgroundFit = ref<NonNullable<BoardLayout['backgroundFit']>>('cover')
const photo = ref<{ url: string, credit: string, page: string }>()
const photoStatus = ref('')
const now = ref(new Date())
const photoDay = computed(() => now.value.toDateString())
watch([background, photoDay], async ([source], _, onCleanup) => {
  let active = true
  onCleanup(() => {
    active = false
  })
  photo.value = undefined
  photoStatus.value = ''
  if (source === 'chalk' || source === 'slate') return
  photoStatus.value = 'Chargement de la photo…'
  try {
    const data = await $fetch<{ url: string, credit: string, page: string }>('/api/backgrounds/' + source)
    const image = new Image()
    image.src = data.url
    await image.decode()
    if (active) {
      photo.value = data
      photoStatus.value = ''
    }
  }
  catch { if (active) photoStatus.value = 'Photo indisponible. Le tableau utilise son fond uni.' }
})
const backgrounds = [
  { value: 'chalk', label: 'Tableau vert', icon: null }, { value: 'slate', label: 'Ardoise bleue', icon: null },
  { value: 'bing', label: 'Photo Bing', icon: Mountain }, { value: 'nasa', label: 'Image de la NASA', icon: Orbit },
  { value: 'met', label: 'Œuvre du Met', icon: Landmark }, { value: 'cleveland', label: 'Œuvre de Cleveland', icon: ImageIcon }
] as const satisfies ReadonlyArray<{ value: Background, label: string, icon: typeof Mountain | null }>
const widgets = ref<Widget[]>([])
const dirty = ref(false)
const notice = ref(''), failed = ref(false)
const busy = ref(false)
const boardView = useTemplateRef('boardView')
const projection = ref<HTMLDialogElement>()
let ownsFullscreen = false
const projecting = ref(false)
const timerStates = reactive(new Map<string, { until: number } | { pausedMs: number }>())
const watchStates = reactive(new Map<string, { since: number } | { elapsedMs: number }>())
const lesson = computed(() => widgets.value.some(w => w.type === 'lesson') ? nextLesson(items.value, now.value) : undefined)
useUpcomingJournal(() => lesson.value?.item)
let tick: ReturnType<typeof setTimeout> | undefined
function updateClock(time = Date.now()) {
  now.value = new Date(time)
  let delay = 1000 - time % 1000
  for (const state of timerStates.values()) {
    if ('until' in state && state.until > time)
      delay = Math.min(delay, (state.until - time) % 1000 || 1000)
  }
  for (const state of watchStates.values()) {
    if ('since' in state) delay = Math.min(delay, 1000 - (time - state.since) % 1000)
  }
  clearTimeout(tick)
  tick = setTimeout(updateClock, delay)
}
onMounted(() => updateClock())
onUnmounted(() => clearTimeout(tick))
function defaultWidgets(): Widget[] {
  return [
    { id: crypto.randomUUID(), type: 'clock' },
    { id: crypto.randomUUID(), type: 'timer', minutes: 5 }
  ]
}
function load(item?: PlannerItem) {
  const layout = item?.data.layout
  activeId.value = item?.id ?? ''
  if (!item) newId = crypto.randomUUID()
  revision.value = item?.revision ?? 0
  title.value = item?.data.title ?? 'Mon écran'
  cardOpacity.value = layout?.cardOpacity ?? 100
  showModuleTitles.value = layout?.showModuleTitles ?? true
  snap.value = layout?.snap ?? true
  background.value = layout?.background || 'chalk'
  backgroundFit.value = layout?.backgroundFit ?? 'cover'
  columns.value = [1, 2, 3].includes(layout?.columns ?? 0) ? layout!.columns : 2
  widgets.value = Array.isArray(layout?.widgets)
    ? JSON.parse(JSON.stringify(layout.widgets.filter(w => w && Object.hasOwn(labels, w.type))))
    : defaultWidgets()
  mode.value = layout?.mode ?? 'grid'
  if (mode.value === 'free') placeWidgets(widgets.value, columns.value)
  timerStates.clear()
  watchStates.clear()
  dirty.value = false
  notice.value = ''
}
onMounted(() => load(screens.value[0]))
watch(screens, (list) => {
  if (dirty.value || busy.value) return
  const current = list.find(i => i.id === activeId.value)
  if (
    (current && revision.value !== current.revision)
    || (activeId.value && !current)
    || (!activeId.value && list.length)
  )
    load(current ?? list[0])
})
async function switchTo(id: string) {
  if (dirty.value && !await ask({ title: 'Abandonner les modifications ?', message: 'Les changements apportés à cet écran ne sont pas enregistrés.', confirm: 'Abandonner', danger: true })) return
  load(screens.value.find(i => i.id === id))
}
function edit() {
  dirty.value = true
  notice.value = ''
}
// Drawing a name, forming groups or moving to the next step during class is not an edit of the screen, like starting a timer.
function play(widget: Widget, patch: BoardPlay) {
  Object.assign(widget, patch)
}
function setMode(next: BoardMode) {
  if (mode.value === next) return
  mode.value = next
  if (next === 'free') placeWidgets(widgets.value, columns.value)
  edit()
}
function place(widget: Widget, frame: BoardFrame) {
  widget.frame = frame
  edit()
}
function inAWeek() {
  const day = new Date(now.value.getFullYear(), now.value.getMonth(), now.value.getDate() + 7)
  return [day.getFullYear(), day.getMonth() + 1, day.getDate()].map(n => String(n).padStart(2, '0')).join('-')
}
function addWidget(type: WidgetType) {
  const defaults: Partial<Record<WidgetType, Partial<Widget>>> = {
    timer: { minutes: 5 },
    instruction: { text: '' },
    countdown: { date: inAWeek(), text: '' },
    groups: { groupBy: 'count', groupValue: 4 }
  }
  widgets.value.push({ id: crypto.randomUUID(), type, ...defaults[type] })
  if (mode.value === 'free') placeWidgets(widgets.value, columns.value)
  edit()
}
function move(index: number, step: number) {
  const [widget] = widgets.value.splice(index, 1)
  if (widget) widgets.value.splice(index + step, 0, widget)
  edit()
}
async function persist() {
  failed.value = false
  if (!title.value.trim() || !widgets.value.length) {
    failed.value = true
    notice.value = 'Donnez un nom à votre écran et ajoutez au moins un module.'
    return
  }
  busy.value = true
  notice.value = ''
  try {
    const id = activeId.value || newId
    await save(
      {
        kind: 'board',
        title: title.value.trim(),
        layout: {
          mode: mode.value,
          background: background.value,
          backgroundFit: backgroundFit.value,
          cardOpacity: cardOpacity.value,
          showModuleTitles: showModuleTitles.value,
          snap: snap.value,
          columns: columns.value,
          widgets: widgets.value
        }
      },
      id,
      revision.value
    )
    const stored = screens.value.find(i => i.id === id)
    activeId.value = id
    revision.value = stored?.revision ?? revision.value + 1
    dirty.value = false
    notice.value = 'Écran enregistré.'
  }
  catch (err) {
    acknowledgeError(err)
    failed.value = true
    notice.value = errorText(err)
  }
  finally {
    busy.value = false
  }
}
async function erase() {
  if (!activeId.value) return
  try {
    busy.value = true
    const id = activeId.value, name = title.value
    await remove(id, revision.value)
    load(screens.value[0])
    deleted('Écran « ' + name + ' » supprimé.', id)
  }
  catch (err) {
    acknowledgeError(err)
    failed.value = true
    notice.value = errorText(err)
  }
  finally {
    busy.value = false
  }
}
function elapsedMs(w: Widget, time: number) {
  const state = watchStates.get(w.id)
  if (!state) return 0
  return 'since' in state ? time - state.since : state.elapsedMs
}
function remainingMs(w: Widget, time: number) {
  const state = timerStates.get(w.id)
  if (!state) return timerSeconds(w) * 1000
  return 'until' in state ? Math.max(0, state.until - time) : state.pausedMs
}
function running(w: Widget) {
  if (w.type === 'stopwatch') {
    const watch = watchStates.get(w.id)
    return !!watch && 'since' in watch
  }
  const state = timerStates.get(w.id)
  return !!state && 'until' in state && state.until > now.value.getTime()
}
function duration(w: Widget) {
  const time = now.value.getTime()
  const n = w.type === 'stopwatch' ? Math.floor(elapsedMs(w, time) / 1000) : Math.ceil(remainingMs(w, time) / 1000)
  const seconds = String(n % 60).padStart(2, '0')
  if (n < 3600) return Math.floor(n / 60) + ':' + seconds
  return Math.floor(n / 3600) + ':' + String(Math.floor(n / 60) % 60).padStart(2, '0') + ':' + seconds
}
function resetTimer(id: string) {
  timerStates.delete(id)
  watchStates.delete(id)
}
function toggleTimer(w: Widget) {
  const time = Date.now()
  if (w.type === 'stopwatch') {
    const state = watchStates.get(w.id)
    watchStates.set(w.id, state && 'since' in state
      ? { elapsedMs: time - state.since }
      : { since: time - elapsedMs(w, time) })
    updateClock(time)
    return
  }
  const ms = remainingMs(w, time)
  if (ms <= 0) return
  const state = timerStates.get(w.id)
  timerStates.set(w.id, state && 'until' in state && ms > 0
    ? { pausedMs: ms }
    : { until: time + ms })
  updateClock(time)
}
/** Adjust the live deadline or paused balance, stopping at zero and retaining the saved duration. */
function adjustTimer(widget: Widget, seconds: number) {
  const time = Date.now()
  const state = timerStates.get(widget.id)
  const remaining = Math.max(0, remainingMs(widget, time) + seconds * 1000)
  timerStates.set(widget.id, remaining > 0 && state && 'until' in state && state.until > time
    ? { until: time + remaining }
    : { pausedMs: remaining })
  updateClock(time)
}
async function project() {
  projecting.value = true
  await nextTick()
  projection.value?.showModal()
  boardView.value?.focusAction()
  if (document.fullscreenElement) return
  try {
    // Fullscreen accepts the document root, while the modal stays in the top layer.
    await document.documentElement.requestFullscreen()
    ownsFullscreen = true
    if (!projecting.value) exitBoardFullscreen()
  }
  catch {
    /* The dialog also supports projection when fullscreen is unavailable. */
  }
}
function exitBoardFullscreen() {
  if (ownsFullscreen && document.fullscreenElement === document.documentElement) void document.exitFullscreen().catch(() => {})
  ownsFullscreen = false
}
function leave() {
  exitBoardFullscreen()
  projection.value?.close()
  projecting.value = false
  void nextTick(() => boardView.value?.focusAction())
}
function fullscreenChanged() {
  if (ownsFullscreen && !document.fullscreenElement && projecting.value) leave()
}
onMounted(() => document.addEventListener('fullscreenchange', fullscreenChanged))
onUnmounted(() => {
  document.removeEventListener('fullscreenchange', fullscreenChanged)
  exitBoardFullscreen()
})
/** Return to the notebook before opening a projected lesson, keeping the board editor mounted. */
function openLesson(item: PlannerItem) {
  if (projecting.value) leave()
  emit('openLesson', item)
}
function removeWidget(index: number) {
  widgets.value.splice(index, 1)
  edit()
}
// The field follows `activeId`, so the current screen stays selected while a confirmation is open.
const chooseScreen = (id: string) => switchTo(id)
</script>

<template>
  <div class="board-workspace">
    <div class="board-tools">
      <LatteSelect
        class="board-select"
        :model-value="activeId"
        label="Disposition enregistrée"
        :options="[{ label: 'Nouvelle disposition', value: '' }, ...screens.map(s => ({ label: s.data.title, value: s.id }))]"
        @update:model-value="chooseScreen"
      />
      <Button
        variant="outlined"
        @click="switchTo('')"
      >
        <Plus :size="16" />Nouveau
      </Button>
      <IconChoiceGroup
        class="board-mode"
        label="Placement des modules"
        :model-value="mode"
        :options="[
          { value: 'grid', label: 'Grille', icon: Grid2X2 },
          { value: 'free', label: 'Placement libre', icon: Move },
        ]"
        @update:model-value="setMode"
      />
    </div>
    <Teleport
      :to="projection ?? 'body'"
      :disabled="!projecting || !projection"
    >
      <BoardViewport
        ref="boardView"
        :title="title"
        :projected="projecting"
        :empty="!widgets.length"
        :background="background"
        :background-fit="backgroundFit"
        :photo="photo"
        @toggle="projecting ? leave() : project()"
      >
        <BoardWidgets
          :widgets="widgets"
          :projected="projecting"
          :columns="columns"
          :card-opacity="cardOpacity"
          :show-module-titles="showModuleTitles"
          :snap="snap"
          :mode="mode"
          :now="now"
          :lesson="lesson"
          :duration="duration"
          :running="running"
          @place="place"
          @open-lesson="openLesson"
          @update="play"
          @toggle="toggleTimer"
          @adjust="adjustTimer"
          @reset="resetTimer"
        />
      </BoardViewport>
    </Teleport>
    <p
      v-if="mode === 'free' && widgets.length"
      class="placement-hint"
    >
      Déplacez ou redimensionnez les modules avec les poignées. Pour ajuster finement, utilisez Alt et les flèches.
    </p>
    <form
      class="board-editor"
      @submit.prevent="persist"
    >
      <header class="board-settings-title">
        <SlidersHorizontal :size="20" /><h2>Réglages de l’écran</h2>
      </header>
      <div class="board-settings-grid">
        <section class="board-appearance">
          <h3>Apparence</h3>
          <label>Nom de l’écran<InputText
            v-model="title"
            required
            maxlength="160"
            @input="edit"
          /></label>
          <fieldset
            v-if="mode === 'grid'"
            class="board-columns"
          >
            <legend>Colonnes</legend>
            <label
              v-for="c in 3"
              :key="c"
            >
              <input
                v-model="columns"
                type="radio"
                name="board-columns"
                :value="c"
                @change="edit"
              >
              <span><i aria-hidden="true"><b
                v-for="n in c"
                :key="n"
              /></i>{{ c }}<span class="sr-only"> {{ c === 1 ? 'colonne' : 'colonnes' }}</span><Check
                v-if="columns === c"
                :size="14"
              /></span>
            </label>
          </fieldset>
          <label
            v-if="mode === 'free'"
            class="check-label"
          ><Checkbox
            v-model="snap"
            binary
            @update:model-value="edit"
          /> Aligner sur les repères</label>
          <fieldset class="board-backgrounds">
            <legend>Fond de l’écran</legend>
            <label
              v-for="option in backgrounds"
              :key="option.value"
            >
              <input
                v-model="background"
                type="radio"
                name="board-background"
                :value="option.value"
                @change="edit"
              >
              <span><i :class="option.value"><component
                :is="option.icon"
                v-if="option.icon"
                :size="15"
              /></i>{{ option.label }}<Check
                v-if="background === option.value"
                :size="14"
              /></span>
            </label>
          </fieldset>
          <LatteSelect
            v-if="background !== 'chalk' && background !== 'slate'"
            v-model="backgroundFit"
            label="Ajustement du fond"
            :options="[{ label: 'Remplir l’écran', value: 'cover' }, { label: 'Afficher l’image entière', value: 'contain' }]"
            @update:model-value="edit"
          />
          <small
            v-if="photoStatus"
            role="status"
          >{{ photoStatus }}</small>
          <label class="opacity-control">
            <span>Opacité des cartes <output for="board-opacity">{{ cardOpacity }} %</output></span>
            <input
              id="board-opacity"
              v-model.number="cardOpacity"
              type="range"
              min="40"
              max="100"
              :aria-valuetext="cardOpacity + ' %'"
              @input="edit"
            >
          </label>
          <label class="check-label"><Checkbox
            v-model="showModuleTitles"
            binary
            @update:model-value="edit"
          /> Afficher les titres des modules</label>
        </section>
        <section class="board-modules">
          <h3>Modules à projeter</h3>
          <div class="widget-rows">
            <BoardModuleSettings
              v-for="(w, index) in widgets"
              :key="w.id"
              v-model:widget="widgets[index]!"
              :index="index"
              :count="widgets.length"
              :mode="mode"
              :columns="columns"
              :links="links"
              @edit="edit"
              @move="move(index, $event)"
              @remove="removeWidget(index)"
              @reset-timer="timerStates.delete(w.id)"
            />
          </div>
          <p
            v-if="!widgets.length"
            class="muted"
          >
            Ajoutez un premier module à projeter.
          </p>
          <div class="module-families">
            <div
              v-for="family in families"
              :key="family.name"
              class="module-add"
              role="group"
              :aria-label="'Ajouter un module · ' + family.name"
            >
              <span class="family-name">{{ family.name }}</span>
              <Button
                v-for="type in family.types"
                :key="type"
                variant="outlined"
                :class="'module-' + type"
                type="button"
                :aria-label="'Ajouter un module ' + labels[type]"
                @click="addWidget(type)"
              >
                <component
                  :is="icons[type]"
                  :size="15"
                />{{ labels[type] }}
              </Button>
            </div>
          </div>
        </section>
      </div>
      <div class="dialog-actions">
        <Button
          v-if="activeId"
          type="button"
          severity="danger"
          variant="text"
          aria-label="Supprimer cet écran"
          @click="erase"
        >
          <template #icon>
            <Trash2 :size="17" />
          </template>
        </Button>
        <Button
          type="submit"
          :disabled="busy"
        >
          <Check :size="17" />Enregistrer
        </Button>
      </div>
      <ActionFeedback
        :message="notice"
        :failed="failed"
      />
    </form>
    <Teleport to="body">
      <dialog
        v-if="projecting"
        ref="projection"
        class="projection light-surface"
        :aria-label="title || 'Écran de classe'"
        @cancel.prevent="leave"
      />
    </Teleport>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.board-workspace {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: var(--space-5);
  container-type: inline-size;
}

.board-tools,
.module-add {
  display: flex;
  align-items: end;
  gap: var(--space-3);
}

.board-tools {
  flex-wrap: wrap;
}

.board-mode {
  margin-inline-start: auto;
}

.placement-hint {
  margin: calc(-1 * var(--space-2)) 0 0;
  font-size: var(--text-md);
  color: var(--board-caption-ink);
  width: fit-content;
  border-radius: var(--radius-xs);
  padding: var(--space-1) var(--space-2);
  background: var(--board-caption);
}

.board-select {
  width: min(310px, 100%);
}

.board-editor {
  padding: clamp(16px, 2.4vw, 28px);
  gap: var(--space-5);

  h3 {
    font-size: var(--text-body);
    color: var(--espresso);
  }

  .dialog-actions {
    margin: 0;
  }

  .dialog-actions span {
    color: var(--muted);
    font-size: var(--text-md);
  }
}

.board-settings-title {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  color: var(--espresso);

  h2 {
    font-size: var(--card-title);
  }
}

.board-settings-grid {
  display: grid;
  gap: var(--space-8);
  grid-template-columns: minmax(0, .9fr) minmax(0, 1.1fr);
}

.board-appearance, .board-modules {
  min-width: 0;
  align-content: start;
  display: grid;
  gap: var(--space-4);
}

.board-appearance fieldset {
  display: grid;
  gap: var(--space-2);
  padding: 0;
  margin: 0;
  border: none;
  min-width: 0;

  legend {
    padding: 0;
    margin-bottom: var(--space-2);
    font-size: var(--text-md);
    font-weight: var(--weight-semibold);
  }

  label {
    position: relative;
    min-width: 0;
    cursor: pointer;
  }

  input {
    position: absolute;
    opacity: 0;
    width: 1px;
    height: 1px;
    padding: 0;
    min-height: 0;
  }

  label > span {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    min-height: 42px;
    padding: var(--space-2);
    border: 1px solid var(--line);
    border-radius: var(--radius-md);
    background: var(--page);
  }

  input:checked + span {
    border-color: var(--roast);
    background: var(--foam);
    color: var(--espresso);
  }

  input:focus-visible + span {
    outline: var(--focus-ring);
    outline-offset: var(--focus-offset);
  }
}

.opacity-control {
  display: grid;
  gap: var(--space-1);

  span {
    display: flex;
    justify-content: space-between;
    align-items: baseline;
  }

  output {
    color: var(--muted);
    font-variant-numeric: tabular-nums;
  }

  input[type='range'] {
    width: 100%;
    padding: 0;
    min-height: 1.5rem;
    accent-color: var(--roast);
    cursor: pointer;
  }
}

.board-columns {
  grid-template-columns: repeat(3, minmax(0, 1fr));

  label > span {
    justify-content: center;
    position: relative;
  }

  // The check sits in the corner so the column diagram stays centred, as on the background tiles.
  span > svg {
    position: absolute;
    right: .7rem;
  }

  i {
    width: 20px;
    height: 15px;
    display: flex;
    gap: 2px;
  }

  b {
    flex: 1;
    border: 1px solid currentcolor;
    border-radius: 2px;
  }
}

.board-backgrounds {
  grid-template-columns: repeat(2, minmax(0, 1fr));

  label > span {
    font-size: var(--text-sm);
  }

  i {
    width: 20px;
    height: 20px;
    border-radius: var(--radius-xs);
    flex: none;
    display: grid;
    place-items: center;
    color: var(--on-chrome-strong);
  }

  .chalk {
    background: var(--board-green);
  }

  .slate {
    background: var(--board-slate);
  }

  .bing {
    background: color-mix(in srgb, var(--board-green) 75%, var(--caramel));
  }

  label:last-of-type:nth-of-type(odd) {
    grid-column: 1 / -1;
  }

  .cleveland {
    background: var(--board-green);
  }

  .met {
    background: var(--roast);
  }

  .nasa {
    background: var(--board-slate);
  }

  span > svg {
    margin-left: auto;
  }
}

.widget-rows {
  gap: var(--space-2);
}

.module-families {
  display: grid;
  gap: var(--space-2);
}

.board-modules .module-add {
  align-items: center;
  gap: var(--space-2);
  flex-wrap: wrap;

  .button {
    min-height: 38px;
    padding: var(--space-2) var(--space-3);
    font-size: var(--text-md);
    background: var(--module-surface);
    border-color: var(--line);

    svg {
      color: var(--module-label);
    }

    &:hover {
      border-color: var(--control-border);
    }
  }
}

.family-name {
  flex-basis: 100%;
  font-size: var(--text-sm);
  font-weight: var(--weight-semibold);
  color: var(--muted);
}

@container (max-width: 45rem) {
  .board-settings-grid {
    grid-template-columns: 1fr;
  }
}

// Lock the notebook behind the dialog even when fullscreen is unavailable.
:global(html:has(dialog.projection[open])) {
  overflow: hidden;
}

.projection,
.projection :deep(.widget-grid),
.projection :deep(.widget) {
  scrollbar-width: none;

  &::-webkit-scrollbar {
    width: 0;
  }
}

.projection {
  position: fixed;
  inset: 0;
  width: 100vw;
  height: 100dvh;
  max-width: none;
  max-height: none;
  margin: 0;
  border: 0;
  padding: 0;
  overflow: hidden;

  &::backdrop {
    background: var(--espresso);
  }
}

@media (width <= #{$sm}) {
  .board-select {
    flex: 1;
    min-width: 0;
  }

  .board-mode {
    flex: 1 0 100%;

    :deep(button) {
      flex: 1;
    }
  }

  .board-editor {
    padding: var(--space-4);
  }

  .module-add {
    align-items: stretch;

    .button {
      padding-inline: var(--space-2);
    }
  }
}
</style>
