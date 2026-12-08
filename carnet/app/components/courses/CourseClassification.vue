<script setup lang="ts">
import { BookOpen, Check, Layers, Pencil, Plus, Trash2, Users } from '@lucide/vue'
import { classKey, classAssignmentId } from '#shared/course-library'
import { visibilitySchool } from '#shared/lesson-visibility'
import type { ItemData, PlannerItem } from '#shared/planner'
import { errorText, schoolName } from '~/utils/planner'

defineEmits<{ close: [] }>()
const { items, save, remove, acknowledgeError } = useWorkspace()
const tab = ref<'Niveaux' | 'Chapitres' | 'Classes'>('Niveaux')
const tabs = [
  { value: 'Niveaux' as const, label: 'Niveaux', icon: Layers },
  { value: 'Chapitres' as const, label: 'Chapitres', icon: BookOpen },
  { value: 'Classes' as const, label: 'Classes', icon: Users }
]
const levelId = ref(''), label = ref(''), editing = ref<PlannerItem>(), error = ref(''), busy = ref(false)
const levels = computed(() => items.value.filter(i => i.data.kind === 'courseLevel'))
const chapters = computed(() => items.value.filter(i => i.data.kind === 'courseChapter' && i.data.levelId === levelId.value))
const assignments = computed(() => new Map(items.value.filter(i => i.data.kind === 'courseClass').map(i => [classKey(i.data), i])))
const classes = computed(() => {
  const found = new Map<string, ItemData>()
  for (const { data } of items.value) {
    if ((data.kind === 'lesson' && data.group) || data.kind === 'courseClass') found.set(classKey(data), data)
  }
  return [...found.entries()].sort(([a], [b]) => a.localeCompare(b, 'fr', { numeric: true }))
})
watch(levels, (rows) => {
  if (!rows.some(r => r.id === levelId.value)) levelId.value = rows[0]?.id || ''
}, { immediate: true })
watch([tab, levelId], () => {
  editing.value = undefined
  label.value = ''
  error.value = ''
})
async function run(action: () => Promise<void>) {
  busy.value = true
  error.value = ''
  try {
    await action()
  }
  catch (issue) {
    acknowledgeError(issue)
    error.value = errorText(issue)
  }
  finally { busy.value = false }
}
function submit() {
  return run(async () => {
    const row = editing.value, title = label.value.trim()
    const chapter = tab.value === 'Chapitres'
    if ((chapter ? chapters : levels).value.some(i => i.id !== row?.id && i.data.title.localeCompare(title, 'fr', { sensitivity: 'base' }) === 0)) throw Error('Ce nom existe déjà.')
    await save({ kind: chapter ? 'courseChapter' : 'courseLevel', title, ...(chapter && { levelId: levelId.value }) }, row?.id || crypto.randomUUID(), row?.revision || 0)
    editing.value = undefined
    label.value = ''
  })
}
function erase(row: PlannerItem) {
  return run(async () => {
    if (items.value.some(i => i.data.levelId === row.id || i.data.chapterId === row.id)) throw Error('Ce classement est encore utilisé. Réattribuez ses fiches, classes ou chapitres avant de le supprimer.')
    if (await useAsk().ask({ title: 'Supprimer « ' + row.data.title + ' » ?', confirm: 'Supprimer', danger: true })) await remove(row.id, row.revision)
  })
}
function assign(key: string, data: ItemData, level: string) {
  return run(async () => {
    const old = assignments.value.get(key)
    if (!level) {
      if (old) await remove(old.id, old.revision)
      return
    }
    await save({ kind: 'courseClass', title: data.kind === 'lesson' ? data.group! : data.title, levelId: level, visibilitySchool: visibilitySchool(data) }, await classAssignmentId(data), old?.revision)
  })
}
</script>

<template>
  <LatteDialog
    :visible="true"
    title="Classement des séances"
    @update:visible="!busy && $emit('close')"
  >
    <IconChoiceGroup
      v-model="tab"
      label="Classement"
      :options="tabs"
    />
    <template v-if="tab === 'Classes'">
      <p>Les fiches importées reprennent le niveau attribué à leur classe.</p>
      <p v-if="!classes.length">
        Les classes apparaîtront ici dès qu’une séance de l’agenda indiquera une classe.
      </p>
      <label
        v-for="[key, data] in classes"
        :key="key"
      >{{ data.kind === 'lesson' ? data.group : data.title }} {{ visibilitySchool(data) && ' · ' + schoolName(visibilitySchool(data)) }}
        <select
          :value="assignments.get(key)?.data.levelId || ''"
          :disabled="busy"
          @change="assign(key, data, ($event.target as HTMLSelectElement).value)"
        >
          <option value="">Sans niveau</option>
          <option
            v-for="level in levels"
            :key="level.id"
            :value="level.id"
          >{{ level.data.title }}</option>
        </select>
      </label>
    </template>
    <template v-else>
      <label v-if="tab === 'Chapitres'">Niveau<select v-model="levelId">
        <option
          v-if="!levels.length"
          value=""
        >Créez d’abord un niveau</option>
        <option
          v-for="level in levels"
          :key="level.id"
          :value="level.id"
        >{{ level.data.title }}</option>
      </select></label>
      <div
        v-for="row in tab === 'Niveaux' ? levels : chapters"
        :key="row.id"
        class="classification-row"
      >
        <strong>{{ row.data.title }}</strong>
        <Button
          variant="text"
          :aria-label="'Renommer ' + row.data.title"
          @click="editing = row; label = row.data.title"
        >
          <template #icon>
            <Pencil :size="16" />
          </template>
        </Button>
        <Button
          severity="danger"
          variant="text"
          :aria-label="'Retirer ' + row.data.title"
          :disabled="busy"
          @click="erase(row)"
        >
          <template #icon>
            <Trash2 :size="16" />
          </template>
        </Button>
      </div>
      <form
        class="course-form"
        @submit.prevent="submit"
      >
        <label>{{ editing ? 'Nouveau nom' : tab === 'Niveaux' ? 'Nouveau niveau' : 'Nouveau chapitre' }}<InputText
          v-model.trim="label"
          required
          maxlength="200"
          :placeholder="tab === 'Niveaux' ? 'Ex. 4e' : 'Ex. Les fractions'"
        /></label>
        <Button
          variant="outlined"
          type="submit"
          :disabled="busy || !label || (tab === 'Chapitres' && !levelId)"
        >
          <component
            :is="editing ? Check : Plus"
            :size="16"
          />{{ editing ? 'Renommer' : 'Ajouter' }}
        </Button>
      </form>
    </template>
    <ActionFeedback
      :message="error"
      failed
    />
  </LatteDialog>
</template>

<style scoped lang="scss">
.classification-row {
  display: flex;
  align-items: center;
  gap: .3rem;
  padding-block: .4rem;
  border-bottom: 1px solid var(--line);

  strong {
    flex: 1;
  }
}
</style>
