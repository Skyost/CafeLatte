<script setup lang="ts">
import { BookOpen, RefreshCw } from '@lucide/vue'

const { items, journalState, conflicts, syncJournal, resolveConflict } = useWorkspace()
const message = ref(''),
  working = ref(false)
async function run(action: () => Promise<unknown>) {
  working.value = true
  message.value = ''
  try {
    await action()
    message.value = 'État du cahier actualisé.'
  }
  catch (e) {
    message.value = e instanceof Error ? e.message : 'Le cahier est indisponible.'
  }
  finally {
    working.value = false
  }
}
</script>

<template>
  <section class="connection-card journal-connection">
    <div class="connection-title">
      <BookOpen
        :size="20"
        aria-hidden="true"
      />
      <h2>Mon espace professeur</h2>
    </div>
    <TeacherConnection />
    <p v-if="journalState?.pending">
      {{ journalState.pending }} séance(s) en attente de transfert vers le cahier distant.
    </p>
    <button
      v-if="journalState?.pending || conflicts.length"
      class="button"
      :disabled="working"
      @click="run(syncJournal)"
    >
      <RefreshCw :size="16" />Actualiser le cahier
    </button>
    <p
      v-if="message"
      role="status"
    >
      {{ message }}
    </p>
    <article
      v-for="conflict in conflicts"
      :key="conflict.itemId"
      class="journal-conflict"
    >
      <h3>
        {{ items.find((i) => i.id === conflict.itemId)?.data.title || 'Séance' }} · Versions à départager
      </h3>
      <div
        v-for="side in ['local', 'remote'] as const"
        :key="side"
      >
        <h4>{{ side === 'local' ? 'Café Latte' : 'Cahier distant' }}</h4>
        <p>{{ conflict[side].content || 'Contenu vide' }}</p>
        <p><b>Travail à faire</b> {{ conflict[side].homework || 'Aucun' }}</p>
        <button
          type="button"
          class="button"
          :disabled="working"
          @click="run(() => resolveConflict(conflict, side))"
        >
          Garder cette version
        </button>
      </div>
    </article>
  </section>
</template>

<style scoped lang="scss">
.journal-connection {
  grid-column: 1/-1;
  display: grid;
  gap: 1.35rem;
  padding: clamp(1.1rem, 3vw, 2rem);

  .connection-title {
    margin: 0;
    padding-bottom: 1.1rem;
    border-bottom: 1px solid var(--line);
  }

  details {
    margin: 0.6rem 0 1rem;
  }

  summary {
    cursor: pointer;
  }
}

.journal-conflict {
  border-top: 1px solid var(--line);
  margin-top: 1rem;
  padding-top: 1rem;

  p {
    white-space: pre-wrap;
    overflow-wrap: anywhere;
  }
}
</style>
