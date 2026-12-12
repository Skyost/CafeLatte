<script setup lang="ts">
import { ArrowLeft, BookOpen, Check, Ellipsis, FileText, Link2, ListChecks, Paperclip, Pencil, Search, SlidersHorizontal, Trash2, Upload } from '@lucide/vue'
import { libraryExtension, type LibraryAccess, type LibraryEdit, type LibraryResource } from '#shared/document-library'
import type { LessonAttachment } from '#shared/lesson-document'

const props = defineProps<{
  kind: 'link' | 'file'
  load: LibraryAccess
  selected: LessonAttachment[]
}>()
const emit = defineEmits<{ close: [], direct: [], select: [LessonAttachment[]] }>()
const resources = shallowRef<LibraryResource[]>([])
const sourceFiles = shallowRef<LessonAttachment[]>([])
const loading = ref(false), error = ref('')
const search = ref(''), since = ref(''), sameClass = ref(false), sameSubject = ref(false), limit = ref(20)
const includeProgressions = ref(true)
const link = computed(() => props.kind === 'link')
const fold = (s: string) => s.normalize('NFD').replace(/\p{M}/gu, '').toLocaleLowerCase('fr')
const matches = computed(() => {
  const needle = fold(search.value.trim())
  return resources.value.filter(row => Boolean(row.attachment.url) === link.value
    && (!since.value || (row.date && row.date >= since.value))
    && (includeProgressions.value || !row.progression)
    && (!sameClass.value || row.sameClass) && (!sameSubject.value || row.sameSubject)
    && (!needle || fold(row.attachment.label + ' ' + (row.attachment.url || '')).includes(needle)))
})
const visible = computed(() => limit.value ? matches.value.slice(0, limit.value) : matches.value)
const dateLabel = new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'UTC' })
function attached(file: LessonAttachment) {
  return props.selected.some((a) => {
    if (a.libraryId) {
      return a.libraryId === file.libraryId
    }
    if (a.url) {
      return a.url === file.url
    }
    if (!a.providerName) {
      return false
    }
    const original = sourceFiles.value.filter(row => row.providerName === a.providerName)
    return original.length === 1 && original[0]!.libraryId === file.libraryId
  })
}
const multiple = ref(false)
const chosen = ref(new Set<string>())
const selection = computed(() => resources.value.map(row => row.attachment).filter(file => chosen.value.has(file.libraryId) && !attached(file)))
function toggleMultiple() {
  multiple.value = !multiple.value
  chosen.value.clear()
}
function chooseResource(file: LibraryResource['attachment']) {
  if (!multiple.value) {
    emit('select', [{ ...file }])
  }
  else if (chosen.value.has(file.libraryId)) {
    chosen.value.delete(file.libraryId)
  }
  else {
    chosen.value.add(file.libraryId)
  }
}
const { ask } = useAsk()
const managing = shallowRef<LibraryResource>()
const name = ref(''), saving = ref(false), notice = ref(''), editError = ref('')
const nameInput = useTemplateRef('nameInput')
const extension = computed(() => managing.value ? libraryExtension(managing.value.attachment) : '')
const targetName = computed(() => name.value.trim() + extension.value)
async function manage(row: LibraryResource) {
  managing.value = row
  editError.value = notice.value = ''
  name.value = row.attachment.label.slice(0, row.attachment.label.length - extension.value.length)
  await nextTick()
  nameInput.value?.focus()
}
async function apply(operation: LibraryEdit['operation']) {
  if (!managing.value || saving.value) {
    return
  }
  const file = managing.value.attachment
  const edit: LibraryEdit = { operation, file, ...(operation === 'rename' && { name: targetName.value }) }
  editError.value = ''
  saving.value = true
  try {
    if (operation === 'delete' && !await ask({ title: 'Supprimer de la bibliothèque ?', message: 'La ressource « ' + file.label + ' » sera supprimée de PRONOTE. Les séances et les devoirs qui utilisent cette ressource peuvent perdre leur pièce jointe.', confirm: 'Supprimer', danger: true })) {
      return
    }
    let result = await props.load(edit)
    if (result.confirmation) {
      if (!await ask({ title: 'Confirmation de PRONOTE', message: result.confirmation, confirm: 'Confirmer la suppression', danger: true })) {
        return
      }
      result = await props.load({ ...edit, confirmation: result.confirmation })
      if (result.confirmation) {
        throw new Error('Les conditions de suppression ont changé. Vérifiez à nouveau la ressource.')
      }
    }
    resources.value = result.resources
    sourceFiles.value = result.attached
    notice.value = operation === 'rename' ? 'Ressource renommée dans PRONOTE.' : 'Ressource supprimée de PRONOTE.'
    managing.value = undefined
  }
  catch (e) { editError.value = e instanceof Error ? e.message : 'La modification a échoué.' }
  finally { saving.value = false }
}
async function refresh() {
  error.value = ''
  loading.value = true
  try {
    const library = await props.load()
    resources.value = library.resources
    sourceFiles.value = library.attached
  }
  catch (e) { error.value = e instanceof Error ? e.message : 'La bibliothèque PRONOTE est indisponible.' }
  finally { loading.value = false }
}
onMounted(refresh)
</script>

<template>
  <LatteDialog
    :title="managing ? 'Gérer la ressource' : link ? 'Ajouter un lien' : 'Joindre un fichier'"
    visible
    @update:visible="!saving && emit('close')"
  >
    <div
      v-if="managing"
      class="manage-resource"
    >
      <Button
        type="button"
        variant="link"
        :disabled="saving"
        @click="managing = undefined"
      >
        <ArrowLeft :size="16" /> Bibliothèque
      </Button>
      <strong class="resource-title"><component
        :is="link ? Link2 : FileText"
        :size="19"
      />{{ managing.attachment.label }}</strong>
      <p>Le nom est partagé par les séances et les devoirs qui utilisent cette ressource.</p>
      <label>Nom dans PRONOTE
        <span class="filename"><input
          ref="nameInput"
          v-model="name"
          :maxlength="500 - extension.length"
          :disabled="saving"
          @keydown.enter.prevent="name.trim() && targetName !== managing.attachment.label && apply('rename')"
        ><span v-if="extension">{{ extension }}</span></span>
      </label>
      <ActionFeedback
        :message="editError"
        :failed="true"
      />
      <div class="edit-actions">
        <Button
          type="button"
          variant="outlined"
          :disabled="saving || !name.trim() || targetName === managing.attachment.label"
          @click="apply('rename')"
        >
          <Pencil :size="15" /> Renommer
        </Button>
        <Button
          type="button"
          severity="danger"
          variant="link"
          :disabled="saving"
          @click="apply('delete')"
        >
          <Trash2 :size="15" /> Supprimer
        </Button>
      </div>
    </div>
    <div
      v-else
      class="library"
    >
      <ActionFeedback
        v-if="notice"
        :message="notice"
      />
      <Button
        type="button"
        variant="outlined"
        class="direct"
        @click="emit('direct')"
      >
        <component
          :is="link ? Link2 : Upload"
          :size="17"
        />{{ link ? 'Saisir une adresse web' : 'Choisir sur mon appareil' }}
      </Button>
      <section>
        <h3><BookOpen :size="18" /> Ma bibliothèque PRONOTE</h3>
        <label class="search">
          <Search
            :size="17"
            aria-hidden="true"
          />
          <InputText
            v-model="search"
            type="search"
            :aria-label="link ? 'Rechercher un lien' : 'Rechercher un fichier'"
            :placeholder="link ? 'Rechercher un lien…' : 'Rechercher un fichier…'"
          />
        </label>
        <details class="filters">
          <summary><SlidersHorizontal :size="15" /> Filtres</summary>
          <div class="fields">
            <label>Utilisés depuis le<InputText
              v-model="since"
              type="date"
            /></label>
            <LatteSelect
              v-model="limit"
              label="Afficher"
              :options="[
                { label: 'Les 10 derniers', value: 10 },
                { label: 'Les 20 derniers', value: 20 },
                { label: 'Les 50 derniers', value: 50 },
                { label: 'Tous les résultats', value: 0 },
              ]"
            />
            <label class="check"><Checkbox
              v-model="sameClass"
              binary
            /> Même classe ou groupe</label>
            <label class="check"><Checkbox
              v-model="sameSubject"
              binary
            /> Même matière</label>
            <label class="check"><Checkbox
              v-model="includeProgressions"
              binary
            /> Inclure les progressions</label>
          </div>
        </details>
        <div
          v-if="!loading && !error && (multiple || matches.length)"
          class="selection-tools"
        >
          <small role="status">{{ visible.length }} sur {{ matches.length }}</small>
          <Button
            type="button"
            variant="link"
            :aria-pressed="multiple"
            @click="toggleMultiple"
          >
            <ListChecks :size="16" />{{ multiple ? 'Annuler la sélection' : 'Sélection multiple' }}
          </Button>
        </div>
        <p
          v-if="loading"
          role="status"
        >
          Lecture de la bibliothèque…
        </p>
        <LatteMessage
          v-else-if="error"
          severity="error"
        >
          <p>{{ error }}</p>
          <Button
            type="button"
            variant="outlined"
            @click="refresh"
          >
            Réessayer
          </Button>
        </LatteMessage>
        <SheetEmptyMessage
          v-else-if="!visible.length"
          :icon="Search"
          :title="link ? 'Aucun lien' : 'Aucun fichier'"
          role="status"
        >
          pour cette recherche.
        </SheetEmptyMessage>
        <template v-else>
          <ul>
            <li
              v-for="row in visible"
              :key="row.attachment.libraryId"
            >
              <button
                type="button"
                class="pick-resource"
                :disabled="attached(row.attachment) || (multiple && !chosen.has(row.attachment.libraryId) && selected.length + selection.length >= 100)"
                :aria-pressed="multiple ? chosen.has(row.attachment.libraryId) : undefined"
                @click="chooseResource(row.attachment)"
              >
                <component
                  :is="link ? Link2 : FileText"
                  :size="19"
                />
                <span>
                  <strong>{{ row.attachment.label }}</strong>
                  <small v-if="row.attachment.url">{{ row.attachment.url }}</small>
                  <small v-if="row.date">
                    <LatteMetadata :items="{ date: dateLabel.format(new Date(row.date)) }" />
                  </small>
                </span>
                <Check
                  v-if="attached(row.attachment) || chosen.has(row.attachment.libraryId)"
                  :size="16"
                  :aria-label="attached(row.attachment) ? 'Déjà joint' : 'Sélectionné'"
                />
              </button>
              <Button
                v-if="row.manageable"
                type="button"
                variant="text"
                :aria-label="'Gérer ' + row.attachment.label"
                title="Gérer la ressource"
                @click="manage(row)"
              >
                <template #icon>
                  <Ellipsis :size="18" />
                </template>
              </Button>
            </li>
          </ul>
        </template>
        <Button
          v-if="multiple"
          type="button"
          class="confirm-selection"
          :disabled="!selection.length"
          @click="emit('select', selection.map(file => ({ ...file })))"
        >
          <Paperclip :size="16" />Joindre la sélection ({{ selection.length }})
        </Button>
      </section>
    </div>
  </LatteDialog>
</template>

<style scoped lang="scss">
.library, .library section {
  display: grid;
  gap: var(--space-3);
  min-width: 0;
}

.direct {
  justify-self: start;
}

.library section {
  padding-top: var(--space-4);
  border-top: 1px solid var(--line);
}

h3, summary, .search, .check {
  display: flex;
  align-items: center;
  gap: var(--space-2);
}

h3, p, ul {
  margin: 0;
}

.search {
  position: relative;

  svg {
    position: absolute;
    left: .75rem;
    color: var(--muted);
  }

  input {
    width: 100%;
    padding-inline-start: var(--space-10);
  }
}

summary {
  width: fit-content;
  cursor: pointer;
}

.fields {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(12rem, 100%), 1fr));
  gap: var(--space-3) var(--space-4);
  padding-block: var(--space-3) var(--space-1);

  label:not(.check) {
    display: grid;
    gap: var(--space-1);
  }
}

ul {
  list-style: none;
  padding: 0;
  overflow: auto;
  max-height: 36vh;
  border: 1px solid var(--line);
  border-radius: var(--radius-md);

  li + li {
    border-top: 1px solid var(--line);
  }

  li {
    display: flex;
    align-items: center;
    padding-inline-end: var(--space-1);
  }

  .pick-resource {
    flex: 1;
    min-width: 0;
    display: flex;
    align-items: center;
    width: 100%;
    gap: var(--space-3);
    padding: var(--space-3);
    background: var(--page);
    border: 0;
    color: var(--espresso);
    text-align: start;

    &:hover:enabled, &:focus-visible {
      background: var(--panel-tint);
    }
  }

  svg {
    flex: none;
  }

  .pick-resource > span {
    display: grid;
    flex: 1;
    gap: var(--space-1);
    min-width: 0;
    overflow-wrap: anywhere;
  }
}

.selection-tools {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: var(--space-2);
}

.pick-resource[aria-pressed="true"] {
  background: var(--panel-tint);
}

.confirm-selection {
  justify-self: end;
}

small {
  color: var(--muted);
}

.manage-resource {
  display: grid;
  gap: var(--space-3);

  > button {
    justify-self: start;
  }

  label {
    display: grid;
    gap: var(--space-1);
  }

  .resource-title, .filename, .edit-actions {
    display: flex;
    align-items: center;
    gap: var(--space-2);
  }

  .resource-title {
    overflow-wrap: anywhere;
  }

  .resource-title svg {
    flex: none;
  }

  .filename input {
    flex: 1;
    min-width: 0;
  }

  .filename span, p {
    color: var(--muted);
  }

  .edit-actions {
    justify-content: space-between;
    flex-wrap: wrap;
  }

}
</style>
