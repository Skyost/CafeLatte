<script setup lang="ts">
import { Check, CheckSquare, ListTodo, NotebookText, Plus, Search, StickyNote } from '@lucide/vue'
import type { PlannerItem, ItemData } from '~/composables/useWorkspace'
import { formatDate } from '~/utils/planner'
import { fold } from '~/utils/search'

const props = defineProps<{ items: PlannerItem[] }>()
const emit = defineEmits<{ edit: [PlannerItem], add: [ItemData['kind']], toggle: [PlannerItem] }>()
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
      <label class="input-with-icon"><Search :size="17" /><input
        v-model="search"
        type="search"
        aria-label="Rechercher un pense-bête"
        placeholder="Rechercher une tâche ou une note…"
      ></label>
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
          <button
            class="check-toggle"
            :class="{ checked: task.data.done }"
            :aria-label="(task.data.done ? 'Rouvrir ' : 'Terminer ') + task.data.title"
            @click="emit('toggle', task)"
          >
            <Check
              v-if="task.data.done"
              :size="13"
            />
          </button><button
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
        <div
          v-else-if="!tasks.some((i) => showDone || !i.data.done)"
          class="sheet-empty"
        >
          <span class="empty-fold"><ListTodo
            :size="22"
            :stroke-width="1.5"
          /></span>
          <p v-if="tasks.length">
            <strong>Tout est fait.</strong> Les tâches terminées restent disponibles ci-dessous.
          </p>
          <p v-else>
            <strong>Rien en attente.</strong> Notez ici ce qu’il reste à faire, avec une échéance si besoin.
          </p>
        </div>
        <label
          v-if="tasks.some((i) => i.data.done)"
          class="check-label"
        ><input
          v-model="showDone"
          type="checkbox"
        > Afficher les tâches terminées</label>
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
        <div
          v-else-if="!notes.length"
          class="sheet-empty"
        >
          <span class="empty-fold"><NotebookText
            :size="22"
            :stroke-width="1.5"
          /></span>
          <p><strong>Aucune note pour l’instant.</strong> Une idée de séance, un code de salle, un rappel pour la réunion…</p>
        </div>
      </section>
    </div>
  </div>
</template>

<style scoped lang="scss">
.library-search {
  display: flex;
  gap: 12px;
  margin-bottom: 20px;

  label {
    width: min(100%, 380px);
  }

  select {
    width: fit-content;
    max-width: 48%;
  }
}

.notebook-columns {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 20px;
  align-items: start;
}

.notes-sheet {
  background: var(--accent-tint);
  border-color: var(--latte);
}

.list-title {
  border-bottom: 1px solid var(--line);
  padding-bottom: 11px;
  margin-bottom: 13px;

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
  gap: 5px;
  min-height: 32px;
  padding: 5px 11px 5px 8px;
  border: 1px solid var(--line);
  border-radius: 999px;
  background: var(--page);
  color: var(--espresso);
  font-size: 0.84rem;
  font-weight: 600;

  &:hover {
    border-color: var(--latte);
    background: var(--foam);
  }
}

.notes-sheet .add-button {
  border-color: var(--latte);
}

.sheet-empty {
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 6px 0 4px;

  .empty-fold {
    flex: none;
    width: 46px;
    height: 46px;
    color: var(--muted);
    background: var(--page);
    border: 1px solid var(--latte);
    border-radius: 10px 10px 10px 2px;
    transform: rotate(-4deg);
  }

  p {
    margin: 0;
    color: var(--muted);
    font-size: 0.88rem;
    line-height: 1.5;
  }

  strong {
    color: var(--espresso);
    font-weight: 600;
  }
}

.memo-task {
  padding-block: 10px;
  border-bottom: 1px solid var(--line);
}

.check-label,
.task-sheet .muted,
.notes-sheet .muted {
  font-size: 0.87rem;
}

.check-label {
  margin-top: 15px;
}

.personal-note {
  display: grid;
  width: 100%;
  gap: 3px;
  text-align: left;
  padding: 12px 0;
  border-bottom: 1px solid var(--latte);

  &:last-child {
    border: 0;
  }

  span {
    white-space: pre-line;
    color: var(--muted);
    font-size: 0.88rem;
  }
}

@media (width <= 960px) {
  .notebook-columns {
    gap: 12px;
  }
}

@media (width <= 720px) {
  .notebook-columns {
    grid-template-columns: 1fr;
  }
}

@media (width <= 465px) {
  .library-search {
    gap: 6px;

    select {
      font-size: 0.8rem;
      padding-inline-start: 5px;
    }
  }
}
</style>
