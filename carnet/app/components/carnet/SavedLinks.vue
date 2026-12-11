<script setup lang="ts">
import { Check, ExternalLink, Link2, Pencil, Trash2 } from '@lucide/vue'
import { webUrl } from '#shared/lesson-document'
import { sourceUuid } from '#shared/calendar'
import { errorText } from '~/utils/planner'
import type { PlannerItem } from '~/composables/useWorkspace'

const { items, save, remove, mode, email, acknowledgeError } = useWorkspace()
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
    if (!webUrl(url.value.trim())) {
      throw Error('Indiquez une adresse HTTP ou HTTPS sans identifiants.')
    }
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
    message.value = ''
    tell('Lien enregistré.')
  }
  catch (e) {
    acknowledgeError(e)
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
    acknowledgeError(e)
    tell(errorText(e), 'error')
  }
  finally {
    pending.value = false
  }
}
onMounted(async () => {
  const key = 'cafe-latte:portal:' + (mode.value === 'account' ? email.value : 'local')
  try {
    const old = localStorage.getItem(key)
    if (!webUrl(old)) {
      return
    }
    const href = new URL(old).href
    if (!list.value.some(i => i.data.url === href)) {
      await save(
        { kind: 'link', title: 'Portail de mon établissement', url: href },
        await sourceUuid('shortcut:' + href),
        0
      )
    }
    localStorage.removeItem(key)
  }
  catch (e) {
    acknowledgeError(e)
    tell(errorText(e), 'error')
  }
})
</script>

<template>
  <section class="bookmark-list">
    <SheetEmptyMessage
      v-if="!list.length"
      :icon="Link2"
      title="Aucun lien pour l’instant."
    >
      Ajoutez un raccourci vers un dossier, une ressource ou le site de votre établissement.
    </SheetEmptyMessage>
    <template v-else>
      <p>Les sites que vous ouvrez en classe.</p>
      <ul>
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
          <Button
            variant="text"
            :aria-label="'Modifier ' + item.data.title"
            @click="edit(item)"
          >
            <template #icon>
              <Pencil :size="16" />
            </template>
          </Button>
          <Button
            severity="danger"
            variant="text"
            :aria-label="'Supprimer ' + item.data.title"
            :disabled="pending"
            @click="erase(item)"
          >
            <template #icon>
              <Trash2 :size="16" />
            </template>
          </Button>
        </li>
      </ul>
    </template>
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
        <label>Nom du lien<InputText
          v-model="title"
          required
          maxlength="300"
          autofocus
        /></label><label>Adresse du site<InputText
          v-model="url"
          required
          type="url"
          maxlength="4096"
          placeholder="https://…"
        /></label>
        <div class="dialog-actions">
          <Button
            type="submit"
            :disabled="pending"
          >
            <Check :size="17" />Enregistrer
          </Button>
        </div>
        <ActionFeedback
          :message="message"
          failed
        />
      </form>
    </LatteDialog>
  </section>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.bookmark-list li {
  display: flex;
  gap: var(--space-3);
  align-items: center;
}

.bookmark-list {
  > p {
    margin: 0 0 var(--space-6);
  }

  ul {
    padding: 0;
    list-style: none;
  }

  li {
    padding: var(--space-3) 0;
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

.open-icon {
  color: var(--muted);
}

@media (width <= #{$sm}) {
  .open-icon {
    display: none;
  }
}
</style>
