<script setup lang="ts">
import { Check, Plus, Trash2 } from '@lucide/vue'
import { documentFor, plainDocument } from '#shared/lesson-document'
import type { ItemData, PlannerItem } from '#shared/planner'
import { assignmentsOf } from '#shared/assignments'
import { errorText } from '~/utils/planner'

const props = defineProps<{ course?: PlannerItem, initialLevel?: string }>()
const emit = defineEmits<{ close: [] }>()
const { items, save, remove, acknowledgeError } = useWorkspace()
const { ask } = useAsk()
const id = props.course?.id || crypto.randomUUID()
const form = reactive<ItemData>(props.course
  ? JSON.parse(JSON.stringify(props.course.data))
  : {
      kind: 'course', title: '', levelId: props.initialLevel
    })
form.attachments ??= []
form.additionalContents ??= []
form.assignments = assignmentsOf(form).map(work => ({ ...work, attachments: work.attachments || [] }))
delete form.homework
const levels = computed(() => items.value.filter(r => r.data.kind === 'courseLevel'))
const chapters = computed(() => items.value.filter(r => r.data.kind === 'courseChapter' && r.data.levelId === form.levelId))
const sessions = computed(() => items.value.filter(r => r.data.courseId === id))
const filesBusy = ref(0), busy = ref(false), error = ref('')
// Keep each rich-text editor and file picker attached to its own block after a removal.
const rowKeys = new WeakMap<object, string>()
function rowKey(row: object) {
  if (!rowKeys.has(row)) {
    rowKeys.set(row, crypto.randomUUID())
  }
  return rowKeys.get(row)!
}
function transfer(value: boolean) {
  filesBusy.value += value ? 1 : -1
}
async function submit(erase = false) {
  if (busy.value || filesBusy.value) {
    return
  }
  busy.value = true
  error.value = ''
  try {
    if (erase) {
      if (sessions.value.length) {
        throw Error('Déliez les séances associées depuis l’agenda avant de retirer cette fiche.')
      }
      if (!await ask({ title: 'Supprimer cette fiche de séance ?', confirm: 'Supprimer', danger: true })) {
        return
      }
      await remove(id, props.course?.revision)
    }
    else {
      await save(form, id, props.course?.revision || 0)
    }
    emit('close')
  }
  catch (issue) {
    acknowledgeError(issue)
    error.value = errorText(issue)
  }
  finally { busy.value = false }
}
</script>

<template>
  <LatteDialog
    :visible="true"
    wide
    :title="course ? 'Fiche de séance' : 'Nouvelle séance'"
    @update:visible="!busy && !filesBusy && emit('close')"
  >
    <form
      class="course-form"
      @submit.prevent="submit()"
    >
      <label>Intitulé de la séance<InputText
        v-model.trim="form.title"
        required
        maxlength="300"
        autofocus
        placeholder="Ex. Partager une fraction"
      /></label>
      <div class="course-fields">
        <LatteSelect
          :model-value="form.levelId"
          label="Niveau"
          :options="[{ label: 'Non classé', value: undefined }, ...levels.map(level => ({ label: level.data.title, value: level.id }))]"
          @update:model-value="form.levelId = $event; form.chapterId = undefined"
        />
        <LatteSelect
          :model-value="form.chapterId || ''"
          label="Chapitre"
          searchable
          :options="[{ label: 'Sans chapitre', value: '' }, ...chapters.map(chapter => ({ label: chapter.data.title, value: chapter.id }))]"
          :disabled="!chapters.length"
          @update:model-value="form.chapterId = $event || undefined"
        />
      </div>
      <CourseSessionLinks
        v-if="course"
        :course-id="id"
      />
      <CourseBlockFields
        v-model:title="form.lessonTitle"
        v-model:category="form.plannedCategory"
        :number="form.additionalContents!.length ? 1 : undefined"
      />
      <LessonContentEditor
        :initial="documentFor(form)"
        label="Contenu de la séance"
        @change="(text, ops) => { form.content = text; form.contentOps = ops }"
      />
      <LessonAttachments
        v-model="form.attachments!"
        @busy="transfer"
      />
      <section
        v-for="(block, index) in form.additionalContents"
        :key="rowKey(block)"
        class="course-form"
      >
        <CourseBlockFields
          v-model:title="block.title"
          v-model:category="block.plannedCategory"
          :number="index + 2"
        />
        <LessonContentEditor
          :initial="block.ops"
          :label="'Contenu ' + (index + 2)"
          @change="(_, ops) => block.ops = ops"
        />
        <LessonAttachments
          v-model="block.attachments"
          @busy="transfer"
        />
        <Button
          type="button"
          severity="danger"
          variant="text"
          :aria-label="'Retirer le contenu ' + (index + 2)"
          :disabled="!!filesBusy"
          @click="form.additionalContents!.splice(index, 1)"
        >
          <template #icon>
            <Trash2 :size="16" />
          </template>
        </Button>
      </section>
      <Button
        type="button"
        variant="link"
        @click="form.additionalContents!.push({ title: '', ops: plainDocument(''), attachments: [] })"
      >
        <Plus :size="15" />Ajouter un contenu
      </Button>
      <section
        v-for="(work, index) in form.assignments"
        :key="rowKey(work)"
        class="course-form"
      >
        <label>Travail à faire {{ index + 1 }}<Textarea
          v-model="work.text"
          rows="2"
        /></label>
        <LessonAttachments
          v-model="work.attachments!"
          @busy="transfer"
        />
        <Button
          type="button"
          severity="danger"
          variant="text"
          :aria-label="'Retirer le travail ' + (index + 1)"
          :disabled="!!filesBusy"
          @click="form.assignments!.splice(index, 1)"
        >
          <template #icon>
            <Trash2 :size="16" />
          </template>
        </Button>
      </section>
      <Button
        type="button"
        variant="link"
        @click="form.assignments!.push({ text: '', attachments: [] })"
      >
        <Plus :size="15" />Ajouter du travail
      </Button>
      <div class="dialog-actions">
        <Button
          v-if="course"
          type="button"
          severity="danger"
          variant="text"
          aria-label="Supprimer la fiche"
          :disabled="busy || !!filesBusy"
          @click="submit(true)"
        >
          <template #icon>
            <Trash2 :size="17" />
          </template>
        </Button>
        <Button
          type="submit"
          :disabled="!!filesBusy || busy"
        >
          <Check :size="17" />Enregistrer
        </Button>
      </div>
      <ActionFeedback
        :message="error"
        failed
      />
    </form>
  </LatteDialog>
</template>
