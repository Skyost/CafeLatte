<script setup lang="ts">
import { CheckSquare, ListTodo, NotebookText, Plus, Search, StickyNote } from '@lucide/vue'
import type { PlannerItem, ItemData } from '~/composables/useWorkspace'
import { formatDate } from '~/utils/planner'
import { fold } from '~/utils/search'

const props = defineProps<{ items: PlannerItem[], toggleTask: (item: PlannerItem, done: boolean) => Promise<void> }>()
const emit = defineEmits<{ edit: [PlannerItem], add: [ItemData['kind']] }>()
const search = ref('')
const showDone = ref(false)
const matches = (i: PlannerItem) =>
  [i.data.title, i.data.content, i.data.homework, i.data.group].some(s =>
    s && fold(s).includes(fold(search.value.trim()))
  )
const tasks = computed(() =>
  props.items
    .filter(i => i.data.kind === 'task' && matches(i))
    .sort((a, b) => (a.data.start || 'z').localeCompare(b.data.start || 'z'))
)
const notes = computed(() => props.items.filter(i => i.data.kind === 'note' && matches(i)))
</script>

<template>
  <div class="library">
    <div class="library-search">
      <label class="input-with-icon"><Search :size="17" /><InputText
        v-model="search"
        type="search"
        aria-label="Rechercher un pense-bête"
        placeholder="Rechercher une tâche ou une note…"
      /></label>
    </div>
    <div class="notebook-columns">
      <section class="task-sheet">
        <div class="list-title">
          <CheckSquare :size="20" />
          <h2>Tâches</h2>
          <button
            class="add-button"
            @click="emit('add', 'task')"
          >
            <Plus :size="16" />Tâche
          </button>
        </div>
        <div
          v-for="task in tasks.filter((i) => showDone || !i.data.done)"
          :key="task.id"
          class="memo-task"
        >
          <TaskCheckbox
            :done="!!task.data.done"
            :label="task.data.title"
            :save="done => toggleTask(task, done)"
          /><button
            class="note-link"
            :class="{ struck: task.data.done }"
            @click="emit('edit', task)"
          >
            {{ task.data.title
            }}<small v-if="task.data.start">{{
              formatDate(task.data.start, {
                day: 'numeric',
                month: 'long',
                hour: '2-digit',
                minute: '2-digit',
              })
            }}</small>
          </button>
        </div>
        <p
          v-if="search.trim() && !tasks.some((i) => showDone || !i.data.done)"
          class="muted"
        >
          Aucune tâche ne correspond à votre recherche.
        </p>
        <SheetEmptyMessage
          v-else-if="!tasks.some((i) => showDone || !i.data.done)"
          :icon="ListTodo"
          :title="tasks.length ? 'Tout est fait.' : 'Rien en attente.'"
        >
          {{ tasks.length ? 'Les tâches terminées restent disponibles ci-dessous.' : 'Notez ici ce qu’il reste à faire, avec une échéance si besoin.' }}
        </SheetEmptyMessage>
        <label
          v-if="tasks.some((i) => i.data.done)"
          class="check-label"
        ><Checkbox
          v-model="showDone"
          binary
        /> Afficher les tâches terminées</label>
      </section>
      <section class="notes-sheet">
        <div class="list-title">
          <StickyNote :size="20" />
          <h2>Notes</h2>
          <button
            class="add-button"
            @click="emit('add', 'note')"
          >
            <Plus :size="16" />Note
          </button>
        </div>
        <button
          v-for="note in notes"
          :key="note.id"
          class="personal-note"
          @click="emit('edit', note)"
        >
          <strong>{{ note.data.title }}</strong><span>{{ note.data.content }}</span>
        </button>
        <p
          v-if="search.trim() && !notes.length"
          class="muted"
        >
          Aucune note ne correspond à votre recherche.
        </p>
        <SheetEmptyMessage
          v-else-if="!notes.length"
          :icon="NotebookText"
          title="Aucune note pour l’instant."
        >
          Une idée de séance, un code de salle, un rappel pour la réunion…
        </SheetEmptyMessage>
      </section>
    </div>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.library-search {
  display: flex;
  gap: var(--space-3);
  margin-bottom: var(--space-5);

  label {
    width: min(100%, 380px);
  }
}

.notebook-columns {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--space-5);
  align-items: start;
}

.notes-sheet {
  --empty-icon-background: color-mix(in srgb, var(--caramel) 24%, var(--accent-tint));

  background: var(--accent-tint);
  border-color: var(--latte);
}

.list-title {
  border-bottom: 1px solid var(--line);
  padding-bottom: var(--space-3);
  margin-bottom: var(--space-3);

  h2 {
    font-size: var(--card-title);
  }

  .add-button {
    margin-left: auto;
  }
}

.add-button {
  display: inline-flex;
  align-items: center;
  gap: var(--space-1);
  min-height: 32px;
  padding: var(--space-1) var(--space-3) var(--space-1) var(--space-2);
  border: 1px solid var(--line);
  border-radius: var(--radius-pill);
  background: var(--page);
  color: var(--espresso);
  font-size: var(--text-sm);
  font-weight: var(--weight-semibold);

  &:hover {
    border-color: var(--latte);
    background: var(--foam);
  }
}

.notes-sheet .add-button {
  border-color: var(--latte);
}

.memo-task {
  padding-block: var(--space-3);
  border-bottom: 1px solid var(--line);
}

.check-label,
.task-sheet .muted,
.notes-sheet .muted {
  font-size: var(--text-md);
}

.check-label {
  margin-top: var(--space-4);
}

.personal-note {
  display: grid;
  width: 100%;
  gap: var(--space-1);
  text-align: left;
  padding: var(--space-3) 0;
  border-bottom: 1px solid var(--latte);

  &:last-child {
    border: 0;
  }

  span {
    white-space: pre-line;
    color: var(--muted);
    font-size: var(--text-md);
  }
}

@media (width <= #{$lg}) {
  .notebook-columns {
    gap: var(--space-3);
  }
}

@media (width <= #{$compact}) {
  .notebook-columns {
    grid-template-columns: 1fr;
  }
}

@media (width <= #{$sm}) {
  .library-search {
    gap: var(--space-2);
  }
}
</style>
