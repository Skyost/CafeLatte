<script setup lang="ts">
import { Archive, ArrowDownWideNarrow, ArrowUpNarrowWide, BookOpen, CalendarPlus, ChevronRight, FileText, ListTree, Plus, Upload } from '@lucide/vue'
import { courseGroups, hasReusableContent, orderedCourses } from '#shared/course-library'
import type { PlannerItem } from '#shared/planner'
import { errorText } from '~/utils/planner'
import { openDocumentTab } from '~/utils/document-tab'
import { fold } from '~/utils/search'

const { items, notebookSession, acknowledgeError } = useWorkspace()
const { importLesson, exportLevel, importArchive } = useCourseLibrary()
const { tell } = useNotice()
const route = useRoute()
const dialog = ref<'edit' | 'organize' | 'import'>(), current = ref<PlannerItem>()
const filter = ref(''), query = ref(''), limit = ref(40), agendaLimit = ref(30)
const busy = ref(false), error = ref(''), notice = ref(''), progress = ref('')
const chooser = useTemplateRef('chooser')
const courses = computed(() => orderedCourses(items.value))
const levels = computed(() => items.value.filter(i => i.data.kind === 'courseLevel'))
const selected = computed(() => courses.value.filter(i => !filter.value || i.data.levelId === filter.value))
const label = computed(() => levels.value.find(i => i.id === filter.value)?.data.title || 'Tous les niveaux')
const chapters = computed(() => new Map(items.value.filter(i => i.data.kind === 'courseChapter').map(i => [i.id, i.data.title])))
/** The visible plans, under the same headings as in the mobile app. */
const groups = computed(() => {
  let left = limit.value
  return courseGroups(items.value, filter.value || undefined).flatMap(({ title, courses: rows }) => {
    const shown = rows.slice(0, left)
    left -= shown.length
    return shown.length ? [{ title, courses: shown }] : []
  })
})
const order = ref<'newest' | 'oldest'>('newest')
/** Lessons worth keeping in the library, so that empty timetable slots never hide them. */
const importable = computed(() => items.value.filter(i => i.data.start && hasReusableContent(i.data)))
const lessons = computed(() => importable.value.filter(i => fold([i.data.title, i.data.lessonTitle, i.data.start?.slice(0, 10), i.data.group].join(' ')).includes(fold(query.value)))
  .sort((a, b) => (order.value === 'newest' ? -1 : 1) * (Date.parse(a.data.start!) - Date.parse(b.data.start!))))
function edit(course?: PlannerItem) {
  current.value = course
  dialog.value = 'edit'
}
function addFromAgenda() {
  query.value = ''
  error.value = ''
  dialog.value = 'import'
}
defineExpose({ add: () => edit(), addFromAgenda })
watch(() => [route.query.fiche, courses.value] as const, ([id, rows]) => {
  const row = rows.find(i => i.id === id)
  if (row && current.value?.id !== id) {
    edit(row)
  }
}, { immediate: true })
watch(filter, () => {
  limit.value = 40
})
watch([query, order], () => {
  agendaLimit.value = 30
})
async function run(action: () => Promise<void>, label = '') {
  if (busy.value) {
    return
  }
  busy.value = true
  progress.value = label
  notice.value = ''
  error.value = ''
  try {
    await action()
  }
  catch (issue) {
    acknowledgeError(issue)
    error.value = errorText(issue)
  }
  finally {
    busy.value = false
    progress.value = ''
  }
}
function closeImport() {
  if (busy.value) {
    return
  }
  dialog.value = undefined
  error.value = ''
}
function importOne(lesson: PlannerItem) {
  return run(async () => {
    const saved = await importLesson(lesson)
    tell('Séance de l’agenda associée à la fiche.')
    edit(saved)
  })
}
async function fromFile(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  input.value = ''
  if (file) {
    await run(async () => {
      const count = await importArchive(file)
      notice.value = count ? count + ' élément(s) importé(s). Les éléments déjà présents ont été conservés.' : 'Cet export figure déjà dans votre bibliothèque.'
    }, 'Importation des fiches…')
  }
}
function pdf() {
  const { check } = notebookSession()
  return run(() => openDocumentTab(label.value, async () => {
    const { coursePdf } = await import('~/utils/course-pdf')
    check()
    return coursePdf(label.value, selected.value, items.value)
  }))
}
</script>

<template>
  <section class="course-library">
    <div class="course-shelf">
      <header class="shelf-head">
        <div class="course-actions">
          <LatteSelect
            v-if="courses.length && levels.length"
            v-model="filter"
            class="level-filter"
            label="Niveau"
            :options="[{ label: 'Tous les niveaux', value: '' }, ...levels.map(level => ({ label: level.data.title, value: level.id }))]"
          />
          <Button
            variant="outlined"
            @click="dialog = 'organize'"
          >
            <ListTree :size="17" />Classement
          </Button>
        </div>
        <div class="course-actions">
          <Button
            v-if="courses.length"
            variant="text"
            title="Exporter la progression en PDF"
            aria-label="Exporter la progression en PDF"
            :disabled="busy || !selected.length"
            @click="pdf"
          >
            <template #icon>
              <FileText :size="18" />
            </template>
          </Button>
          <Button
            v-if="courses.length"
            variant="text"
            title="Exporter les fiches avec leurs fichiers"
            aria-label="Exporter les fiches avec leurs fichiers"
            :disabled="busy || !selected.length"
            @click="run(() => exportLevel(filter || undefined))"
          >
            <template #icon>
              <Archive :size="18" />
            </template>
          </Button>
          <Button
            variant="text"
            title="Importer un export de séances"
            aria-label="Importer un export de séances"
            :disabled="busy"
            @click="chooser?.click()"
          >
            <template #icon>
              <Upload :size="18" />
            </template>
          </Button>
          <input
            ref="chooser"
            hidden
            type="file"
            accept=".json,application/json"
            @change="fromFile"
          >
        </div>
      </header>
      <ActionFeedback
        v-if="dialog !== 'import'"
        :message="error || notice"
        :progress="progress"
        :failed="!!error"
        success
      />
      <SheetEmptyMessage
        v-if="!courses.length"
        :icon="BookOpen"
        title="Votre bibliothèque de séances est vide."
      >
        Créez une fiche ou choisissez une séance de l’agenda à conserver.
      </SheetEmptyMessage>
      <SheetEmptyMessage
        v-else-if="!selected.length"
        :icon="BookOpen"
        title="Aucune fiche pour ce niveau."
      >
        <template #action>
          <Button
            variant="link"
            size="small"
            @click="filter = ''"
          >
            Afficher tous les niveaux
          </Button>
        </template>
      </SheetEmptyMessage>
      <section
        v-for="group in groups"
        :key="group.title"
        class="course-group"
      >
        <h2
          v-if="groups.length > 1 || group.title"
          class="form-section"
        >
          {{ group.title || (filter ? 'Sans chapitre' : 'Non classé') }}
        </h2>
        <button
          v-for="row in group.courses"
          :key="row.id"
          class="course-entry"
          @click="edit(row)"
        >
          <i
            class="course-symbol"
            aria-hidden="true"
          ><BookOpen :size="19" /></i>
          <span>
            <strong>{{ row.data.title }}</strong>
            <small v-if="!filter && chapters.has(row.data.chapterId || '')">{{ chapters.get(row.data.chapterId!) }}</small>
          </span>
          <ChevronRight
            :size="17"
            aria-hidden="true"
          />
        </button>
      </section>
      <Button
        v-if="selected.length > limit"
        variant="outlined"
        @click="limit += 40"
      >
        Afficher la suite
      </Button>
    </div>
    <CourseEditor
      v-if="dialog === 'edit'"
      :course="current"
      :initial-level="filter || undefined"
      @close="dialog = undefined"
    />
    <CourseClassification
      v-if="dialog === 'organize'"
      @close="dialog = undefined"
    />
    <LatteDialog
      v-if="dialog === 'import'"
      :visible="true"
      title="Importer depuis l’agenda"
      @update:visible="closeImport"
    >
      <label>Rechercher une séance<InputText
        v-model.trim="query"
        type="search"
        placeholder="Matière, classe ou date"
      /></label>
      <IconChoiceGroup
        v-model="order"
        label="Ordre des séances"
        :options="[
          { value: 'newest', label: 'Plus récentes', icon: ArrowDownWideNarrow },
          { value: 'oldest', label: 'Plus anciennes', icon: ArrowUpNarrowWide },
        ]"
      />
      <p>Les documents de la séance seront copiés dans votre bibliothèque.</p>
      <p
        v-if="busy"
        role="status"
      >
        Copie de la séance et de ses documents…
      </p>
      <LatteMessage
        v-if="error"
        severity="error"
      >
        {{ error }}
      </LatteMessage>
      <p v-if="!lessons.length">
        {{ importable.length ? 'Aucune séance correspondante.' : 'Les séances de l’agenda apparaîtront ici dès que leur cahier de textes sera rempli.' }}
      </p>
      <button
        v-for="row in lessons.slice(0, agendaLimit)"
        :key="row.id"
        class="course-entry"
        :disabled="busy || courses.some(c => c.id === row.data.courseId)"
        @click="importOne(row)"
      >
        <CalendarPlus :size="20" />
        <CourseSessionLabel :data="row.data" />
        <small v-if="courses.some(c => c.id === row.data.courseId)">Déjà reliée</small><Plus
          v-else
          :size="16"
        />
      </button>
      <Button
        v-if="lessons.length > agendaLimit"
        variant="outlined"
        @click="agendaLimit += 30"
      >
        Afficher la suite
      </Button>
    </LatteDialog>
  </section>
</template>

<style scoped lang="scss">
.course-library {
  display: grid;
  gap: var(--space-5);
}

.course-shelf {
  padding: clamp(var(--space-4), 3vw, var(--space-8));
  border: 1px solid var(--line);
  background: var(--page);
  border-radius: var(--radius-lg);

  > :deep(.latte-message) {
    margin-bottom: var(--space-3);
  }
}

.shelf-head {
  display: flex;
  flex-wrap: wrap;
  justify-content: space-between;
  align-items: end;
  gap: var(--space-3);
  padding-bottom: var(--space-4);

  .level-filter {
    min-width: min(12rem, 100%);
  }
}

.course-group + .course-group {
  margin-top: var(--space-6);
}

.course-group > h2 {
  padding-bottom: var(--space-2);
}

.course-entry {
  display: flex;
  align-items: center;
  gap: var(--space-4);
  width: 100%;
  text-align: left;
  border-top: 1px solid var(--line);
  padding: var(--space-3) var(--space-1);

  &:enabled:hover {
    background: var(--foam);
  }

  .course-symbol {
    display: grid;
    place-items: center;
    flex: none;
    width: 2.4rem;
    height: 2.4rem;
    border-radius: var(--radius-md);
    background: var(--foam);
    color: var(--crema);
  }

  > span {
    display: grid;
    flex: 1;
    min-width: 0;
    gap: var(--space-1);
    overflow-wrap: anywhere;
  }

  small {
    color: var(--muted);
  }
}
</style>
