<script setup lang="ts">
import { Trash2 } from '@lucide/vue'
import type { LibraryAccess } from '#shared/document-library'
import type { JournalBlock } from '#shared/journal-blocks'
import type { TextOp } from '#shared/lesson-document'

/** A PRONOTE content type offered for this block, with the type chosen in the notebook. */
export type BlockCategory = { key?: string, label: string, name: string, selected: string, ambiguous: boolean }

/** The block is changed in place: its title and documents are saved with the lesson. */
const block = defineModel<JournalBlock>('block', { required: true })
defineProps<{
  /** Position of the block, from 0. */
  index: number
  /** Whether the lesson has several blocks, which are then numbered and removable. */
  several: boolean
  categories: BlockCategory[]
  categoryOptions: string[]
  readOnly: boolean
  /** Recreates the text editor when its content is replaced from outside. */
  editorKey: string | number
  revision?: number
  itemId?: string
  draftPrefix?: string
  loadLibrary?: LibraryAccess
  fileBusy: boolean
}>()
const emit = defineEmits<{
  category: [category: BlockCategory, value: string]
  text: [text: string, ops: TextOp[]]
  remove: []
  busy: [started: boolean]
}>()
</script>

<template>
  <section
    class="content-block"
    :aria-label="'Contenu ' + (index + 1)"
  >
    <div class="content-fields">
      <label>{{ several ? 'Titre du contenu ' + (index + 1) : 'Titre de la séance' }}<InputText
        v-model="block.title"
        :readonly="readOnly"
        maxlength="1000"
        :placeholder="readOnly ? 'Non renseigné' : 'Ex. Triangles et constructions'"
      /></label>
      <LatteSelect
        v-for="(category, j) in categories"
        :key="j"
        :model-value="category.selected"
        :label="category.label"
        :options="[
          ...category.name ? [] : [{ label: readOnly ? 'Non renseigné' : 'Choisir un type', value: '' }],
          ...[...new Set([...categoryOptions, category.name, category.selected].filter(Boolean))].map(name => ({ label: name, value: name })),
        ]"
        :disabled="readOnly || category.ambiguous"
        @update:model-value="emit('category', category, $event)"
      />
    </div>
    <LessonContentEditor
      :key="editorKey"
      :label="several ? 'Texte du contenu ' + (index + 1) : 'Contenu de la séance'"
      :read-only="readOnly"
      :initial="block.ops"
      :revision="revision"
      @change="(text, ops) => emit('text', text, ops)"
    />
    <LessonAttachments
      v-model="block.attachments"
      :read-only="readOnly"
      :item-id="itemId"
      :draft-prefix="draftPrefix"
      :load-library="loadLibrary"
      @busy="emit('busy', $event)"
    />
    <Button
      v-if="several && !readOnly"
      type="button"
      severity="danger"
      variant="link"
      :disabled="fileBusy"
      @click="emit('remove')"
    >
      <Trash2
        :size="15"
        aria-hidden="true"
      />Retirer ce contenu
    </Button>
  </section>
</template>

<style scoped lang="scss">
.content-block {
  display: grid;
  gap: var(--space-3);
}

.content-fields {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 15rem), 1fr));
  gap: var(--space-3);

  label {
    min-width: 0;
  }
}
</style>
