<script setup lang="ts">
import { assignmentDate, assignmentDue } from '#shared/journal-blocks'
import type { LibraryAccess } from '#shared/document-library'
import type { Assignment } from '#shared/assignments'
import { BookOpen, Plus, Trash2 } from '@lucide/vue'

// The homework of a lesson, each with its due date and its documents.
const props = defineProps<{ addOnOpen?: boolean, readOnly?: boolean, /** Reusable plans have no date, so their homework has no deadline either. */ undated?: boolean, itemId?: string, draftPrefix?: string, fileBusy: boolean, loadLibrary?: LibraryAccess }>()
const emit = defineEmits<{ busy: [boolean] }>()
const assignments = defineModel<(Assignment & { attachments: NonNullable<Assignment['attachments']> })[]>({ required: true })
const fields = useTemplateRef<{ $el: HTMLTextAreaElement }[]>('instructions')
const initialRow = ref<number>()

/** Focus the new instructions even when several existing homework rows precede them. */
async function addAssignment() {
  const index = assignments.value.length
  assignments.value.push({ text: '', attachments: [] })
  await nextTick()
  fields.value?.find(field => Number(field.$el.dataset.index) === index)?.$el.focus()
}
onMounted(() => {
  if (props.addOnOpen && !props.readOnly) {
    initialRow.value = assignments.value.length
    void addAssignment()
  }
})
</script>

<template>
  <EntrySection
    title="Travail à faire"
    :icon="BookOpen"
    :fixed="undated"
    preference="homework"
    :expanded="addOnOpen && !readOnly"
    :count="assignments.length"
  >
    <p v-if="readOnly && !assignments.length">
      Aucun devoir donné pendant cette séance.
    </p>
    <div
      v-for="(task, index) in assignments"
      :key="index"
      class="assignment-row"
      :class="{ undated }"
    >
      <label>Devoir {{ index + 1 }}<Textarea
        ref="instructions"
        v-model="task.text"
        :data-index="index"
        :autofocus="index === initialRow"
        :readonly="readOnly"
        rows="2"
        maxlength="10000"
      /></label>
      <label
        v-if="!undated && !readOnly"
        class="assignment-due"
      >Échéance<InputText
        type="date"
        :model-value="assignmentDate(task.due)"
        @update:model-value="task.due = $event || undefined"
      /><small v-if="task.due && !assignmentDate(task.due)">{{ task.due }}</small></label>
      <span
        v-else-if="!undated"
        class="assignment-due"
      ><small>Échéance</small><strong>{{ assignmentDue(task.due) || 'Non précisée' }}</strong></span>
      <Button
        v-if="!readOnly"
        type="button"
        variant="text"
        severity="danger"
        :aria-label="'Retirer le devoir ' + (index + 1)"
        :disabled="fileBusy"
        @click="assignments.splice(index, 1)"
      >
        <template #icon>
          <Trash2 :size="16" />
        </template>
      </Button>
      <LessonAttachments
        v-if="!readOnly || task.attachments.length"
        v-model="task.attachments"
        class="work-attachments"
        heading="Documents du devoir"
        :item-id="itemId"
        :draft-prefix="draftPrefix"
        :load-library="loadLibrary"
        :read-only="readOnly"
        @busy="emit('busy', $event)"
      />
    </div>
    <Button
      v-if="!readOnly"
      type="button"
      variant="link"
      class="add-assignment"
      @click="addAssignment"
    >
      <Plus :size="16" />Ajouter un devoir
    </Button>
  </EntrySection>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.add-assignment {
  justify-self: start;
}

.assignment-row {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(9rem, 12rem) auto;
  align-items: start;
  gap: var(--space-3);
  padding: var(--space-3);
  border: 1px solid var(--line);
  border-radius: var(--radius-md);
  background: var(--page);

  &.undated {
    grid-template-columns: minmax(0, 1fr) auto;
  }
}

.work-attachments {
  grid-column: 1 / -1;
}

@media (width <= #{$md}) {
  .assignment-row {
    grid-template-columns: minmax(0, 1fr) auto;
  }

  .assignment-row > label {
    grid-column: 1;
  }

  .assignment-row > button {
    grid-area: 1 / 2;
  }
}

.assignment-due {
  display: grid;
  gap: var(--space-2);

  strong {
    font-weight: var(--weight-medium);
  }
}
</style>
