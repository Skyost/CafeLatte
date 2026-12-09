<script setup lang="ts">
import { ListChecks, Plus, X } from '@lucide/vue'
import type { ItemData } from '~/composables/useWorkspace'

// The checklist to prepare before a lesson or event.
const todos = defineModel<NonNullable<ItemData['todos']>>({ required: true })
const pending = defineModel<string>('pending', { required: true })
function addTodo() {
  if (pending.value.trim()) {
    todos.value.push({ id: crypto.randomUUID(), text: pending.value.trim(), done: false })
    pending.value = ''
  }
}
</script>

<template>
  <section class="todo-editor lesson-panel">
    <h3><ListChecks :size="18" /> À prévoir</h3>
    <div
      v-for="(todo, index) in todos"
      :key="todo.id"
      class="todo-row"
    >
      <label><Checkbox
        v-model="todo.done"
        binary
      /><span :class="{ struck: todo.done }">{{
        todo.text
      }}</span></label><Button
        type="button"
        variant="text"
        size="small"
        :aria-label="'Retirer ' + todo.text"
        @click="todos.splice(index, 1)"
      >
        <template #icon>
          <X :size="16" />
        </template>
      </Button>
    </div>
    <div class="inline-input">
      <InputText
        v-model="pending"
        maxlength="300"
        aria-label="Tâche à prévoir"
        placeholder="Ajouter une tâche…"
        @keydown.enter.prevent="addTodo"
      /><Button
        type="button"
        variant="text"
        aria-label="Ajouter la tâche"
        @click="addTodo"
      >
        <template #icon>
          <Plus :size="18" />
        </template>
      </Button>
    </div>
  </section>
</template>

<style scoped lang="scss">
.todo-editor h3 {
  margin-bottom: var(--space-2);
}

.todo-row {
  justify-content: space-between;
}

.inline-input {
  display: flex;
  gap: var(--space-1);
  align-items: center;

  input {
    flex: 1;
  }

  .icon-button {
    border: 1px solid var(--line);
  }
}
</style>
