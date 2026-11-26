<script setup lang="ts">
import { ExternalLink, Link2, Pencil, Trash2 } from '@lucide/vue'
import { webUrl } from '#shared/lesson-document'
import { sourceUuid } from '#shared/calendar'
import { errorText } from '~/utils/planner'
import type { PlannerItem } from '~/composables/useWorkspace'

const { items, save, remove, mode, email } = useWorkspace()
const list = computed(() =>
  items.value
    .filter(i => i.data.kind === 'link' && webUrl(i.data.url))
    .sort((a, b) => a.data.title.localeCompare(b.data.title, 'fr'))
)
const editing = ref(false),
  current = ref<PlannerItem>(),
  title = ref(''),
  url = ref(''),
  message = ref(''),
  pending = ref(false)
const { tell, deleted } = useNotice()
const hostOf = (url: string) => new URL(url).host
let editingId = ''
function edit(item?: PlannerItem) {
  editingId = item?.id ?? crypto.randomUUID()
  current.value = item
  title.value = item?.data.title ?? ''
  url.value = item?.data.url ?? ''
  message.value = ''
  editing.value = true
}
defineExpose({ add: () => edit() })
async function submit() {
  pending.value = true
  try {
    if (!webUrl(url.value.trim())) throw Error('Indiquez une adresse HTTP ou HTTPS sans identifiants.')
    await save(
      {
        kind: 'link',
        title: title.value.trim(),
        url: new URL(url.value.trim()).href
      },
      editingId,
      current.value?.revision ?? 0
    )
    editing.value = false
    message.value = 'Lien enregistré.'
  }
  catch (e) {
    message.value = errorText(e)
  }
  finally {
    pending.value = false
  }
}
async function erase(item: PlannerItem) {
  message.value = ''
  pending.value = true
  try {
    await remove(item.id, item.revision)
    deleted('Lien « ' + item.data.title + ' » supprimé.', item.id)
  }
  catch (e) {
    tell(errorText(e), true)
  }
  finally {
    pending.value = false
  }
}
onMounted(async () => {
  const key = 'cafe-latte:portal:' + (mode.value === 'account' ? email.value : 'local')
  try {
    const old = localStorage.getItem(key)
    if (!webUrl(old)) return
    const href = new URL(old).href
    if (!list.value.some(i => i.data.url === href))
      await save(
        { kind: 'link', title: 'Portail de mon établissement', url: href },
        await sourceUuid('shortcut:' + href),
        0
      )
    localStorage.removeItem(key)
  }
  catch (e) {
    message.value = errorText(e)
  }
})
</script>

<template>
  <section class="bookmark-list">
    <div class="bookmark-head">
      <p>Les sites que vous ouvrez en classe.</p>
    </div>
    <p
      v-if="!list.length"
      class="empty-links"
    >
      Ajoutez un premier lien vers un dossier, une ressource ou le site de votre établissement.
    </p>
    <ul v-else>
      <li
        v-for="item in list"
        :key="item.id"
      >
        <Link2
          class="bookmark-icon"
          :size="20"
        />
        <a
          :href="item.data.url"
          target="_blank"
          rel="noopener noreferrer"
        ><strong>{{ item.data.title }}</strong><small>{{ hostOf(item.data.url!) }}</small></a>
        <ExternalLink
          :size="15"
          class="open-icon"
          aria-hidden="true"
        />
        <button
          class="icon-button"
          :aria-label="'Modifier ' + item.data.title"
          @click="edit(item)"
        >
          <Pencil :size="16" />
        </button>
        <button
          class="icon-button danger-icon"
          :aria-label="'Supprimer ' + item.data.title"
          :disabled="pending"
          @click="erase(item)"
        >
          <Trash2 :size="16" />
        </button>
      </li>
    </ul>
    <p
      v-if="message && !editing"
      role="status"
    >
      {{ message }}
    </p>
    <LatteDialog
      v-if="editing"
      :visible="true"
      :title="current ? 'Modifier le lien' : 'Ajouter un lien'"
      @update:visible="!pending && (editing = false)"
    >
      <form
        class="entry-form"
        @submit.prevent="submit"
      >
        <label>Nom du lien<input
          v-model="title"
          required
          maxlength="300"
          autofocus
        ></label><label>Adresse du site<input
          v-model="url"
          required
          type="url"
          maxlength="4096"
          placeholder="https://…"
        ></label>
        <p
          v-if="message"
          role="alert"
        >
          {{ message }}
        </p>
        <button
          class="button primary"
          :disabled="pending"
        >
          Enregistrer
        </button>
      </form>
    </LatteDialog>
  </section>
</template>

<style scoped lang="scss">
.bookmark-head,
.bookmark-list li {
  display: flex;
  gap: 0.8rem;
  align-items: center;
}

.bookmark-head {
  justify-content: space-between;
  flex-wrap: wrap;
  margin-bottom: 1.5rem;

  p {
    margin: 0;
  }
}

.bookmark-list {
  ul {
    padding: 0;
    list-style: none;
  }

  li {
    padding: 0.8rem 0;
    border-bottom: 1px solid var(--line);
  }

  li a {
    min-width: 0;
    flex: 1;
    color: inherit;
    text-decoration: none;
    overflow-wrap: anywhere;
  }

  small {
    display: block;
    color: var(--roast);
  }

  a:hover strong,
  a:focus-visible strong {
    text-decoration: underline;
  }
}

.bookmark-icon {
  color: var(--roast);
}

.empty-links {
  border-left: 3px solid var(--caramel);
  padding: 1rem;
  max-width: 38rem;
}

.open-icon {
  color: var(--muted);
}

@media (width <= 480px) {
  .open-icon {
    display: none;
  }
}
</style>
