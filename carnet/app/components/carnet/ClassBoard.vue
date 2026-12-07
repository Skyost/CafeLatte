<script setup lang="ts">
import { nextLesson } from '#shared/next-lesson'
import { ArrowDown, ArrowUp, Check, Grid2X2, Image as ImageIcon, Landmark, Mountain, Move, Orbit, Plus, Save, SlidersHorizontal, Trash2, X } from '@lucide/vue'
import { families, icons, labels, voices } from '~/utils/board-widgets'
import type { PlannerItem } from '~/composables/useWorkspace'
import { errorText } from '~/utils/planner'
import {
  type BoardFrame,
  type BoardLayout,
  type BoardMode,
  type BoardPlay,
  type BoardWidget,
  drawRound,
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
function updateWidget(widget: Widget, patch: Pick<Widget, 'voice' | 'drawn'>) {
  Object.assign(widget, patch)
  edit()
}
// Drawing a name, forming groups or moving to the next step during class is not an edit of the screen, like starting a timer.
function play(widget: Widget, patch: BoardPlay) {
  Object.assign(widget, patch)
}
function updateRoster(widget: Widget, text: string) {
  widget.text = text
  updateWidget(widget, { drawn: drawRound(text, widget.drawn).selected })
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
function chooseLink(widget: Widget, id: string) {
  const link = links.value.find(l => l.id === id)
  if (link) {
    widget.url = link.data.url
    widget.text = link.data.title
  }
  edit()
}
function setUrl(widget: Widget, value: string) {
  const url = value.trim()
  if (url) widget.url = url
  else delete widget.url
  edit()
}
function setDuration(widget: Widget, unit: 'minutes' | 'seconds', event: Event) {
  widget[unit] = Number((event.target as HTMLInputElement).value)
  timerStates.delete(widget.id)
  edit()
}
async function chooseScreen(event: Event) {
  const el = event.target as HTMLSelectElement
  const chosen = el.value
  // Keep the current screen selected while the question is open.
  el.value = activeId.value
  await switchTo(chosen)
  el.value = activeId.value
}
</script>

<template>
  <div class="board-workspace">
    <div class="board-tools">
      <label class="board-select">Disposition enregistrée<select
        :value="activeId"
        @change="chooseScreen"
      >
        <option value="">Nouvelle disposition</option>
        <option
          v-for="s in screens"
          :key="s.id"
          :value="s.id"
        >{{ s.data.title }}</option>
      </select></label>
      <Button
        variant="outlined"
        @click="switchTo('')"
      >
        <Plus :size="16" />Nouveau
      </Button>
      <div
        class="seg board-mode"
        role="group"
        aria-label="Placement des modules"
      >
        <button
          v-for="option in (['grid', 'free'] as const)"
          :key="option"
          type="button"
          :class="{ selected: mode === option }"
          :aria-pressed="mode === option"
          @click="setMode(option)"
        >
          <component
            :is="option === 'grid' ? Grid2X2 : Move"
            :size="16"
          />
          {{ option === 'grid' ? 'Grille' : 'Placement libre' }}
        </button>
      </div>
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
          ><input
            v-model="snap"
            type="checkbox"
            @change="edit"
          > Aligner sur les repères</label>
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
          <label v-if="background !== 'chalk' && background !== 'slate'">Ajustement du fond
            <select
              v-model="backgroundFit"
              @change="edit"
            >
              <option value="cover">Remplir l’écran</option>
              <option value="contain">Afficher l’image entière</option>
            </select>
          </label>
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
          <label class="check-label"><input
            v-model="showModuleTitles"
            type="checkbox"
            @change="edit"
          > Afficher les titres des modules</label>
        </section>
        <section class="board-modules">
          <h3>Modules à projeter</h3>
          <div class="widget-rows">
            <article
              v-for="(w, index) in widgets"
              :key="w.id"
              :class="'module-' + w.type"
            >
              <div class="widget-settings-head">
                <component
                  :is="icons[w.type]"
                  :size="18"
                /><strong>{{ labels[w.type] }}</strong><Button
                  type="button"
                  variant="text"
                  size="small"
                  aria-label="Déplacer vers le haut"
                  :disabled="index === 0"
                  @click="move(index, -1)"
                >
                  <template #icon>
                    <ArrowUp :size="16" />
                  </template>
                </Button><Button
                  type="button"
                  variant="text"
                  size="small"
                  aria-label="Déplacer vers le bas"
                  :disabled="index === widgets.length - 1"
                  @click="move(index, 1)"
                >
                  <template #icon>
                    <ArrowDown :size="16" />
                  </template>
                </Button><Button
                  type="button"
                  variant="text"
                  size="small"
                  aria-label="Retirer le module"
                  @click="removeWidget(index)"
                >
                  <template #icon>
                    <X :size="16" />
                  </template>
                </Button>
              </div>
              <label
                v-if="w.type === 'clock' || w.type === 'analog'"
                class="check-label"
              ><input
                v-model="w.showSeconds"
                type="checkbox"
                @change="edit"
              > Afficher les secondes</label>
              <label v-if="w.type === 'instruction'">Consigne à projeter<Textarea
                v-model="w.text"
                rows="2"
                maxlength="3000"
                @input="edit"
              />
              </label>
              <label v-if="w.type === 'voice'">Niveau attendu<select
                :value="w.voice ?? 'silent'"
                @change="updateWidget(w, { voice: ($event.target as HTMLSelectElement).value as keyof typeof voices })"
              >
                <option
                  v-for="(level, key) in voices"
                  :key="key"
                  :value="key"
                >{{ level.label }}</option>
              </select></label>
              <label v-if="w.type === 'draw'">Liste de tirage · une entrée par ligne<textarea
                :value="w.text"
                rows="4"
                maxlength="3000"
                placeholder="Groupe bleu&#10;Groupe vert&#10;Groupe ocre"
                @input="updateRoster(w, ($event.target as HTMLTextAreaElement).value)"
              /></label>
              <template v-if="w.type === 'countdown'">
                <label>Événement<InputText
                  v-model="w.text"
                  maxlength="120"
                  placeholder="le contrôle de géométrie"
                  @input="edit"
                /></label>
                <label>Date<input
                  v-model="w.date"
                  type="date"
                  required
                  @input="edit"
                ></label>
              </template>
              <label v-if="w.type === 'steps'">Étapes · une par ligne<textarea
                :value="w.text"
                rows="4"
                maxlength="3000"
                placeholder="Lire l’énoncé&#10;Chercher seul&#10;Comparer en binôme"
                @input="w.text = ($event.target as HTMLTextAreaElement).value; edit()"
              /></label>
              <p
                v-if="w.type === 'lesson'"
                class="module-hint"
              >
                Affiche la séance en cours, ou la suivante de la journée, avec son contenu et le travail à faire.
              </p>
              <template v-if="w.type === 'qr'">
                <label v-if="links.length">Lien du carnet<select
                  :value="links.find(l => l.data.url === w.url)?.id ?? ''"
                  @change="chooseLink(w, ($event.target as HTMLSelectElement).value)"
                >
                  <option value="">Autre adresse</option>
                  <option
                    v-for="link in links"
                    :key="link.id"
                    :value="link.id"
                  >{{ link.data.title }}</option>
                </select></label>
                <label>Adresse<input
                  :value="w.url"
                  type="url"
                  maxlength="2000"
                  placeholder="https://"
                  @input="setUrl(w, ($event.target as HTMLInputElement).value)"
                ></label>
                <label>Légende · facultative<InputText
                  v-model="w.text"
                  maxlength="120"
                  @input="edit"
                /></label>
              </template>
              <template v-if="w.type === 'groups'">
                <label>Liste des élèves · un nom par ligne<Textarea
                  v-model="w.text"
                  rows="4"
                  maxlength="3000"
                  @input="edit"
                /></label>
                <div class="module-grid-options">
                  <label>Former<select
                    v-model="w.groupBy"
                    @change="edit"
                  >
                    <option value="count">un nombre de groupes</option>
                    <option value="size">des groupes de</option>
                  </select></label>
                  <label>{{ w.groupBy === 'size' ? 'Élèves par groupe' : 'Nombre de groupes' }}<input
                    v-model.number="w.groupValue"
                    type="number"
                    min="2"
                    max="30"
                    required
                    @input="edit"
                  ></label>
                </div>
              </template>
              <fieldset
                v-if="w.type === 'timer'"
                class="timer-duration"
              >
                <legend>Durée de départ</legend>
                <label>Minutes<input
                  type="number"
                  min="0"
                  max="240"
                  :value="w.minutes ?? 5"
                  @input="setDuration(w, 'minutes', $event)"
                ></label>
                <label>Secondes<input
                  type="number"
                  min="0"
                  max="59"
                  :value="w.seconds ?? 0"
                  @input="setDuration(w, 'seconds', $event)"
                ></label>
              </fieldset>
              <div
                v-if="mode === 'grid' && columns > 1"
                class="module-grid-options"
              >
                <label>Largeur<select
                  :value="Math.min(w.span ?? 1, columns)"
                  @change="w.span = Number(($event.target as HTMLSelectElement).value); edit()"
                >
                  <option
                    v-for="span in columns"
                    :key="span"
                    :value="span"
                  >
                    {{ span }} {{ span === 1 ? 'colonne' : 'colonnes' }}
                  </option>
                </select></label>
                <label
                  v-if="index > 0"
                  class="check-label"
                ><input
                  v-model="w.newRow"
                  type="checkbox"
                  @change="edit"
                > Nouvelle ligne</label>
              </div>
            </article>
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
          <Save :size="16" />Enregistrer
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
.board-workspace {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: 19px;
  container-type: inline-size;
}

.board-tools,
.module-add {
  display: flex;
  align-items: end;
  gap: 10px;
}

.board-tools {
  flex-wrap: wrap;
}

.board-mode {
  margin-inline-start: auto;

  button {
    display: inline-flex;
    align-items: center;
    justify-content: center;
    gap: .45rem;
  }
}

.placement-hint {
  margin: -.5rem 0 0;
  font-size: .85rem;
  color: var(--board-caption-ink);
  width: fit-content;
  border-radius: 5px;
  padding: .25rem .45rem;
  background: var(--board-caption);
}

.module-grid-options {
  display: flex;
  flex-wrap: wrap;
  gap: .5rem 1rem;
  align-items: end;

  .check-label {
    min-height: 42px;
  }
}

.timer-duration {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 7rem));
  gap: .65rem;
  margin: 0;
  border: 0;
  padding: 0;

  legend {
    margin-block-end: .4rem;
    padding: 0;
    font-weight: 600;
  }
}

.board-select {
  width: min(310px, 100%);
}

// Settings rows use the same tint as the module they configure on the board.
.widget-rows article {
  color: var(--ink);
  border: 1px solid var(--line);
  background: var(--module-surface);
}

.board-editor {
  padding: clamp(16px, 2.4vw, 28px);
  gap: 1.35rem;

  h3 {
    font-size: 1rem;
    color: var(--espresso);
  }

  .dialog-actions {
    margin: 0;
  }

  .dialog-actions span {
    color: var(--muted);
    font-size: .86rem;
  }
}

.board-settings-title {
  display: flex;
  align-items: center;
  gap: .65rem;
  color: var(--espresso);

  h2 {
    font-size: var(--card-title);
  }
}

.board-settings-grid {
  display: grid;
  gap: 1.75rem;
  grid-template-columns: minmax(0, .9fr) minmax(0, 1.1fr);
}

.board-appearance, .board-modules {
  min-width: 0;
  align-content: start;
  display: grid;
  gap: .9rem;
}

.board-appearance fieldset {
  display: grid;
  gap: .45rem;
  padding: 0;
  margin: 0;
  border: none;
  min-width: 0;

  legend {
    padding: 0;
    margin-bottom: .4rem;
    font-size: .88rem;
    font-weight: 600;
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
    gap: .5rem;
    min-height: 42px;
    padding: .45rem .6rem;
    border: 1px solid var(--line);
    border-radius: 7px;
    background: var(--page);
  }

  input:checked + span {
    border-color: var(--roast);
    background: var(--foam);
    color: var(--espresso);
  }

  input:focus-visible + span {
    outline: 2px solid var(--crema);
    outline-offset: 2px;
  }
}

.opacity-control {
  display: grid;
  gap: .3rem;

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
    font-size: .83rem;
  }

  i {
    width: 20px;
    height: 20px;
    border-radius: 4px;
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
  gap: .5rem;

  article {
    padding: .55rem .75rem;
    border-radius: 8px;
  }

  label {
    margin-top: .55rem;
  }

  input[type='number'] {
    max-width: 7rem;
  }
}

.widget-settings-head {
  gap: .35rem;

  strong {
    margin-right: auto;
  }

  > svg {
    color: var(--module-label);
  }

  .icon-button {
    width: 32px;
    height: 32px;
  }
}

.module-families {
  display: grid;
  gap: .6rem;
}

.board-modules .module-add {
  align-items: center;
  gap: .45rem;
  flex-wrap: wrap;

  .button {
    min-height: 38px;
    padding: .4rem .65rem;
    font-size: .85rem;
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
  font-size: .8rem;
  font-weight: 600;
  color: var(--muted);
}

.module-hint {
  margin: 0;
  font-size: .88rem;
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

@media (width <= 465px) {
  .board-select {
    flex: 1;
    min-width: 0;
  }

  .board-mode {
    flex: 1 0 100%;

    button {
      flex: 1;
    }
  }

  .board-editor {
    padding: 14px;
  }

  .module-add {
    align-items: stretch;

    select {
      flex: 1;
    }

    .button {
      padding-inline: 8px;
    }
  }
}
</style>
