<script setup lang="ts">
import { Check, Download, ExternalLink, Eye, FileText, Link2, Paperclip, Pencil, Trash2 } from '@lucide/vue'
import { isJournalBusy } from '~/utils/api-response'
import { openDocumentTab } from '~/utils/document-tab'
import type { LibraryAccess } from '#shared/document-library'
import { webUrl, type LessonAttachment } from '#shared/lesson-document'
import { addLessonFile, downloadLessonFile, readPronoteDocument } from '~/utils/lesson-files'

const props = defineProps<{ heading?: string, itemId?: string, draftPrefix?: string, readOnly?: boolean, loadLibrary?: LibraryAccess }>()
const rows = defineModel<LessonAttachment[]>({ required: true })
const emit = defineEmits<{ busy: [boolean] }>()
const { mode, accountRequest } = useWorkspace()
const headingId = useId()
const chooser = ref<HTMLInputElement>(),
  replaceAt = ref<number>()
const busy = ref(false),
  error = shallowRef<string | Error>('')
const preview = shallowRef<{ attachment: LessonAttachment, document: File | string }>()
const linkSchool = computed(() => teacherReconnectPortal(error.value))
const editing = ref<number>()
function editRow(i: number) {
  error.value = ''
  if (editing.value !== undefined && editing.value !== i && !finishEdit()) {
    return
  }
  editing.value = i
}
function finishEdit() {
  const row = editing.value === undefined ? undefined : rows.value[editing.value]
  if (row && (!row.label.trim() || (row.url !== undefined && !webUrl(row.url)))) {
    error.value = 'Indiquez un nom et une adresse valide pour ce lien.'
    return false
  }
  editing.value = undefined
  error.value = ''
  return true
}
const libraryKind = ref<'file' | 'link'>()
function choose(kind: 'file' | 'link') {
  if (!finishEdit()) {
    return
  }
  if (props.loadLibrary) {
    libraryKind.value = kind
  }
  else {
    direct(kind)
  }
}
function direct(kind: 'file' | 'link') {
  libraryKind.value = undefined
  if (kind === 'file') {
    pick()
  }
  else {
    addLink()
  }
}
function selectResources(files: LessonAttachment[]) {
  rows.value = [...rows.value, ...files]
  libraryKind.value = undefined
}
function addLink() {
  if (!finishEdit()) {
    return
  }
  rows.value.push({ label: '', url: '' })
  editing.value = rows.value.length - 1
}
function removeRow(i: number) {
  rows.value.splice(i, 1)
  if (editing.value === i) {
    editing.value = undefined
  }
  else if (editing.value !== undefined && editing.value > i) {
    editing.value--
  }
}
function pick(index?: number) {
  replaceAt.value = index
  if (chooser.value) {
    chooser.value.multiple = index === undefined
    chooser.value.click()
  }
}
async function fileChanged(e: Event) {
  const el = e.target as HTMLInputElement,
    files = Array.from(el.files || [])
  if (!files.length) {
    return
  }
  busy.value = true
  emit('busy', true)
  error.value = ''
  try {
    if (replaceAt.value === undefined && rows.value.length + files.length > 100) {
      throw Error('Vous pouvez joindre jusqu’à 100 documents et liens par contenu ou devoir.')
    }
    const selected: LessonAttachment[] = []
    for (const file of files) {
      selected.push(await addLessonFile(file, mode.value === 'local', accountRequest, props.draftPrefix))
    }
    if (replaceAt.value === undefined) {
      rows.value = [...rows.value, ...selected]
    }
    else {
      rows.value.splice(replaceAt.value, 1, selected[0]!)
    }
  }
  catch (e) {
    error.value = e instanceof Error ? e.message : 'Le fichier n’a pas pu être ajouté.'
  }
  finally {
    busy.value = false
    emit('busy', false)
    el.value = ''
  }
}
async function readDocument(a: LessonAttachment) {
  if (preview.value?.attachment === a) {
    return preview.value.document
  }
  return readPronoteDocument(a, props.itemId, accountRequest)
}

async function open(a: LessonAttachment, inline = false) {
  if (inline && preview.value?.attachment === a) {
    preview.value = undefined
    return
  }
  busy.value = true
  emit('busy', true)
  error.value = ''
  try {
    if (a.fileId) {
      await downloadLessonFile(a, mode.value === 'local', accountRequest, props.draftPrefix)
    }
    else if (inline) {
      preview.value = { attachment: a, document: await readDocument(a) }
    }
    else {
      await openDocumentTab(a.label, () => readDocument(a))
    }
  }
  catch (e) {
    error.value = e instanceof Error ? e : 'Le document n’a pas pu être ouvert.'
  }
  finally {
    busy.value = false
    emit('busy', false)
  }
}
</script>

<template>
  <section
    class="files"
    :aria-labelledby="headingId"
  >
    <h4
      :id="headingId"
      class="field-label"
    >
      {{ heading || 'Documents et liens' }}
    </h4>
    <article
      v-for="(a, i) in rows"
      :key="i"
      class="attachment"
    >
      <div class="file-summary">
        <span class="file-symbol"><Link2
          v-if="a.url !== undefined"
          :size="19"
        /><FileText
          v-else
          :size="19"
        /></span>
        <div class="file-name">
          <strong>{{ a.label || 'Nouveau lien' }}</strong><small>{{ a.providerName ? 'Document PRONOTE' : a.url !== undefined ? 'Lien web' : 'Fichier joint' }}</small>
        </div>
        <div class="attachment-actions">
          <Button
            v-if="webUrl(a.url)"
            as="a"
            variant="outlined"
            :href="a.url"
            target="_blank"
            rel="noopener noreferrer"
          >
            <ExternalLink :size="15" />Ouvrir
          </Button>
          <Button
            v-else-if="a.fileId || (a.providerName && itemId && mode === 'account')"
            type="button"
            variant="outlined"
            :title="a.providerName ? 'Ouvrir dans un nouvel onglet' : undefined"
            :disabled="busy"
            @click="open(a)"
          >
            <template v-if="a.fileId">
              <Download :size="15" />Télécharger
            </template>
            <template v-else>
              <ExternalLink :size="15" />Ouvrir
            </template>
          </Button>
          <Button
            v-if="a.providerName && itemId && mode === 'account'"
            type="button"
            variant="text"
            :aria-label="'Aperçu de ' + a.label"
            title="Aperçu"
            :aria-expanded="preview?.attachment === a"
            :disabled="busy"
            @click="open(a, true)"
          >
            <template #icon>
              <Eye :size="16" />
            </template>
          </Button>
          <Button
            v-if="!readOnly"
            type="button"
            variant="text"
            :aria-label="'Modifier ' + (a.label || 'le lien')"
            :aria-expanded="editing === i"
            :disabled="busy"
            @click="editing === i ? finishEdit() : editRow(i)"
          >
            <template #icon>
              <Pencil :size="15" />
            </template>
          </Button>
        </div>
      </div>
      <template v-if="preview?.attachment === a">
        <TeacherDocumentPreview
          v-if="typeof preview.document !== 'string'"
          :file="preview.document"
        />
        <Button
          v-else
          as="a"
          variant="link"
          :href="preview.document"
          target="_blank"
          rel="noopener noreferrer"
        >
          Ouvrir le lien du cours <ExternalLink :size="15" />
        </Button>
      </template>
      <div
        v-if="editing === i"
        class="file-edit"
      >
        <label>Nom du document<InputText
          v-model.trim="a.label"
          :readonly="!!a.libraryId"
          required
          maxlength="500"
        /></label>
        <label v-if="a.url !== undefined">Adresse du lien<InputText
          v-model.trim="a.url"
          :readonly="!!a.libraryId"
          type="url"
          required
          placeholder="https://"
        /></label>
        <div class="file-actions">
          <Button
            type="button"
            variant="outlined"
            :disabled="busy"
            @click="finishEdit"
          >
            <Check :size="15" />Terminer
          </Button>
          <Button
            type="button"
            variant="link"
            :disabled="busy"
            @click="pick(i)"
          >
            Remplacer par un fichier
          </Button>
          <Button
            v-if="a.url === undefined"
            type="button"
            variant="link"
            :disabled="busy"
            @click="rows.splice(i, 1, { label: a.label, url: '' })"
          >
            Remplacer par un lien
          </Button>
          <Button
            type="button"
            severity="danger"
            variant="text"
            :aria-label="'Retirer ' + a.label"
            :disabled="busy"
            @click="removeRow(i)"
          >
            <template #icon>
              <Trash2 :size="16" />
            </template>
          </Button>
        </div>
      </div>
    </article>
    <input
      ref="chooser"
      multiple
      hidden
      type="file"
      @change="fileChanged"
    >
    <div
      v-if="!readOnly"
      class="file-actions"
    >
      <Button
        type="button"
        variant="outlined"
        :disabled="busy || rows.length >= 100"
        aria-label="Joindre un fichier"
        @click="choose('file')"
      >
        <Paperclip
          :size="16"
          aria-hidden="true"
        />Fichier
      </Button>
      <Button
        type="button"
        variant="outlined"
        :disabled="busy || rows.length >= 100"
        aria-label="Ajouter un lien"
        @click="choose('link')"
      >
        <Link2
          :size="16"
          aria-hidden="true"
        />Lien
      </Button>
    </div>
    <TeacherLibraryPicker
      v-if="libraryKind && loadLibrary"
      :kind="libraryKind"
      :load="loadLibrary"
      :selected="rows"
      @direct="direct(libraryKind)"
      @select="selectResources"
      @close="libraryKind = undefined"
    />
    <p
      v-if="busy"
      role="status"
    >
      Traitement du document…
    </p>
    <ActionFeedback
      :message="error instanceof Error ? error.message : error"
      :failed="!isJournalBusy(error)"
    >
      <TeacherReconnect
        v-if="linkSchool"
        :portal="linkSchool"
      />
    </ActionFeedback>
  </section>
</template>

<style scoped lang="scss">
.files > button {
  justify-self: start;
}

.files {
  display: grid;
  gap: var(--space-3);
}

.files h4 {
  margin: 0;
}

.file-actions {
  display: flex;
  align-items: center;
  gap: var(--space-2);
  margin: 0;
  flex-wrap: wrap;
}

.attachment {
  container-type: inline-size;
  display: grid;
  gap: var(--space-2);
  padding: var(--space-3);
  border: 1px solid var(--line);
  background: var(--page);
  border-radius: var(--radius-md);
}

.file-actions a {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
}

.files input[hidden] {
  display: none;
}

.file-summary {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr) auto;
  align-items: center;
  gap: var(--space-2);
}

.attachment-actions {
  display: flex;
  align-items: center;
  gap: var(--space-1);

  [aria-expanded="true"] {
    background: var(--foam);
  }
}

@container (max-width: 27rem) {
  .file-summary {
    grid-template-columns: auto minmax(0, 1fr);
  }

  .attachment-actions {
    grid-column: 1 / -1;
    justify-self: end;
  }
}

.file-symbol {
  display: grid;
  place-items: center;
  width: 36px;
  height: 36px;
  border-radius: var(--radius-md);
  background: var(--foam);
  color: var(--espresso);
}

.file-name {
  min-width: 0;
  overflow-wrap: anywhere;

  small {
    display: block;
  }
}

.file-edit {
  display: grid;
  gap: var(--space-3);
  border-top: 1px solid var(--line);
  padding-top: var(--space-3);
}
</style>
