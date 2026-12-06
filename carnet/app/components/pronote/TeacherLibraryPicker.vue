<script setup lang="ts">
import { BookOpen, Check, FileText, Link2, Search, SlidersHorizontal, Upload } from '@lucide/vue'
import type { LessonLibrary, LibraryResource } from '#shared/document-library'
import type { LessonAttachment } from '#shared/lesson-document'

const props = defineProps<{
  kind: 'link' | 'file'
  load: () => Promise<LessonLibrary>
  selected: LessonAttachment[]
}>()
const emit = defineEmits<{ close: [], direct: [], select: [LessonAttachment] }>()
const resources = shallowRef<LibraryResource[]>([])
const sourceFiles = shallowRef<LessonAttachment[]>([])
const loading = ref(false), error = ref('')
const search = ref(''), since = ref(''), sameClass = ref(false), sameSubject = ref(false), limit = ref(20)
const includeProgressions = ref(true)
const link = computed(() => props.kind === 'link')
const fold = (s: string) => s.normalize('NFD').replace(/\p{M}/gu, '').toLocaleLowerCase('fr')
const matches = computed(() => {
  const needle = fold(search.value.trim())
  return resources.value.filter(row => Boolean(row.attachment.url) === link.value
    && (!since.value || (row.date && row.date >= since.value))
    && (includeProgressions.value || !row.progression)
    && (!sameClass.value || row.sameClass) && (!sameSubject.value || row.sameSubject)
    && (!needle || fold(row.attachment.label + ' ' + (row.attachment.url || '')).includes(needle)))
})
const visible = computed(() => limit.value ? matches.value.slice(0, limit.value) : matches.value)
const dateLabel = new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'UTC' })
function attached(file: LessonAttachment) {
  return props.selected.some((a) => {
    if (a.libraryId) return a.libraryId === file.libraryId
    if (a.url) return a.url === file.url
    if (!a.providerName) return false
    const original = sourceFiles.value.filter(row => row.providerName === a.providerName)
    return original.length === 1 && original[0]!.libraryId === file.libraryId
  })
}
async function refresh() {
  error.value = ''
  loading.value = true
  try {
    const library = await props.load()
    resources.value = library.resources
    sourceFiles.value = library.attached
  }
  catch (e) { error.value = e instanceof Error ? e.message : 'La bibliothèque PRONOTE est indisponible.' }
  finally { loading.value = false }
}
onMounted(refresh)
</script>

<template>
  <LatteDialog
    :title="link ? 'Ajouter un lien' : 'Joindre un fichier'"
    visible
    @update:visible="emit('close')"
  >
    <div class="library">
      <button
        type="button"
        class="button direct"
        @click="emit('direct')"
      >
        <component
          :is="link ? Link2 : Upload"
          :size="17"
        />{{ link ? 'Saisir une adresse web' : 'Choisir sur mon appareil' }}
      </button>
      <section>
        <h3><BookOpen :size="18" /> Ma bibliothèque PRONOTE</h3>
        <label class="search">
          <Search
            :size="17"
            aria-hidden="true"
          />
          <input
            v-model="search"
            type="search"
            :aria-label="link ? 'Rechercher un lien' : 'Rechercher un fichier'"
            :placeholder="link ? 'Rechercher un lien…' : 'Rechercher un fichier…'"
          >
        </label>
        <details class="filters">
          <summary><SlidersHorizontal :size="15" /> Filtres</summary>
          <div class="fields">
            <label>Utilisés depuis le<input
              v-model="since"
              type="date"
            ></label>
            <label>Afficher<select v-model="limit">
              <option :value="10">Les 10 derniers</option><option :value="20">Les 20 derniers</option>
              <option :value="50">Les 50 derniers</option><option :value="0">Tous les résultats</option>
            </select></label>
            <label class="check"><input
              v-model="sameClass"
              type="checkbox"
            > Même classe ou groupe</label>
            <label class="check"><input
              v-model="sameSubject"
              type="checkbox"
            > Même matière</label>
            <label class="check"><input
              v-model="includeProgressions"
              type="checkbox"
            > Inclure les progressions</label>
          </div>
        </details>
        <p
          v-if="loading"
          role="status"
        >
          Lecture de la bibliothèque…
        </p>
        <div
          v-else-if="error"
          role="alert"
        >
          <p>{{ error }}</p>
          <button
            type="button"
            class="button"
            @click="refresh"
          >
            Réessayer
          </button>
        </div>
        <SheetEmptyMessage
          v-else-if="!visible.length"
          :icon="Search"
          :title="link ? 'Aucun lien' : 'Aucun fichier'"
          role="status"
        >
          pour cette recherche.
        </SheetEmptyMessage>
        <template v-else>
          <small role="status">{{ visible.length }} sur {{ matches.length }}</small>
          <ul>
            <li
              v-for="row in visible"
              :key="row.attachment.libraryId"
            >
              <button
                type="button"
                :disabled="attached(row.attachment)"
                @click="emit('select', { ...row.attachment })"
              >
                <component
                  :is="link ? Link2 : FileText"
                  :size="19"
                />
                <span><strong>{{ row.attachment.label }}</strong>
                  <small v-if="row.date || row.attachment.url">{{ [row.date && dateLabel.format(new Date(row.date)), row.attachment.url].filter(Boolean).join(' · ') }}</small>
                </span>
                <Check
                  v-if="attached(row.attachment)"
                  :size="16"
                  aria-label="Déjà joint"
                />
              </button>
            </li>
          </ul>
        </template>
      </section>
    </div>
  </LatteDialog>
</template>

<style scoped lang="scss">
.library, .library section {
  display: grid;
  gap: .75rem;
  min-width: 0;
}

.direct {
  justify-self: start;
}

.library section {
  padding-top: 1rem;
  border-top: 1px solid var(--line);
}

h3, summary, .search, .check {
  display: flex;
  align-items: center;
  gap: .5rem;
}

h3, p, ul {
  margin: 0;
}

.search {
  position: relative;

  svg {
    position: absolute;
    left: .75rem;
    color: var(--muted);
  }

  input {
    width: 100%;
    padding-inline-start: 2.3rem;
  }
}

summary {
  width: fit-content;
  cursor: pointer;
}

.fields {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(12rem, 100%), 1fr));
  gap: .65rem 1rem;
  padding-block: .75rem .25rem;

  label:not(.check) {
    display: grid;
    gap: .3rem;
  }
}

ul {
  list-style: none;
  padding: 0;
  overflow: auto;
  max-height: 36vh;
  border: 1px solid var(--line);
  border-radius: .6rem;

  li + li {
    border-top: 1px solid var(--line);
  }

  button {
    display: flex;
    align-items: center;
    width: 100%;
    gap: .7rem;
    padding: .65rem .8rem;
    background: var(--page);
    border: 0;
    color: var(--espresso);
    text-align: start;

    &:hover:enabled, &:focus-visible {
      background: var(--panel-tint);
    }
  }

  svg {
    flex: none;
  }

  span {
    display: grid;
    flex: 1;
    overflow-wrap: anywhere;
  }
}

small {
  color: var(--muted);
}
</style>
