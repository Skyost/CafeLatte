<script setup lang="ts">
import { assignmentDate, assignmentDue } from '#shared/journal-blocks'
import type { Assignment } from '#shared/assignments'
import { BookOpen, Plus, Trash2 } from '@lucide/vue'

// The homework of a lesson, each with its due date and its documents.
defineProps<{ readOnly: boolean, itemId?: string, draftPrefix?: string, fileBusy: boolean }>()
const emit = defineEmits<{ busy: [boolean] }>()
const assignments = defineModel<(Assignment & { attachments: NonNullable<Assignment['attachments']> })[]>({ required: true })
</script>

<template>
  <section class="assignment-editor lesson-panel">
    <h3><BookOpen :size="18" /> Travail à faire</h3>
    <div
      v-for="(task, index) in assignments"
      :key="index"
      class="assignment-row"
    >
      <label>Devoir {{ index + 1 }}<textarea
        v-model="task.text"
        :readonly="readOnly"
        rows="2"
        maxlength="10000"
      /></label>
      <label
        v-if="!readOnly"
        class="assignment-due"
      >Échéance<input
        type="date"
        :value="assignmentDate(task.due)"
        @input="task.due=($event.target as HTMLInputElement).value || undefined"
      ><small v-if="task.due && !assignmentDate(task.due)">{{ task.due }}</small></label>
      <span
        v-else
        class="assignment-due"
      ><small>Échéance</small><strong>{{ assignmentDue(task.due) || 'Non précisée' }}</strong></span>
      <button
        v-if="!readOnly"
        type="button"
        class="icon-button"
        :aria-label="'Retirer le devoir ' + (index + 1)"
        :disabled="fileBusy"
        @click="assignments.splice(index, 1)"
      >
        <Trash2 :size="16" />
      </button>
      <details
        v-if="!readOnly || task.attachments.length"
        class="work-files"
      >
        <summary>Documents du devoir ({{ task.attachments.length }})</summary>
        <LessonAttachments
          v-model="task.attachments"
          class="work-attachments"
          :item-id="itemId"
          :draft-prefix="draftPrefix"
          :read-only="readOnly"
          @busy="emit('busy', $event)"
        />
      </details>
    </div>
    <button
      v-if="!readOnly"
      type="button"
      class="button"
      @click="assignments.push({ text: '', attachments: [] })"
    >
      <Plus :size="16" />Ajouter un devoir
    </button>
  </section>
</template>

<style scoped lang="scss">
.assignment-editor {
  display: grid;
  gap: .75rem;
}

.assignment-editor > button {
  justify-self: start;
}

.assignment-row {
  .work-files {
    grid-column: 1 / -1;
  }

  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(9rem, 12rem) auto;
  align-items: start;
  gap: .75rem;
  padding: .85rem;
  border: 1px solid var(--line);
  border-radius: 8px;
  background: var(--page);
}

.work-attachments {
  padding: .65rem 0 0;
  border: 0;
  background: transparent;
}

@media (width <= 600px) {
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
  gap: .35rem;
  color: var(--muted);

  strong {
    font-weight: 550;
    color: var(--ink);
  }
}
</style>
