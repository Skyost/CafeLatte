<script setup lang="ts">
import { BookOpen, CalendarDays, CheckSquare, Link2, Monitor, Search, StickyNote, Users } from '@lucide/vue'
import { timetableTitle } from '#shared/planner'
import type { PlannerItem } from '~/composables/useWorkspace'
import { formatDate, kindNames } from '~/utils/planner'
import { searchNotebook } from '~/utils/search'

const emit = defineEmits<{ close: [], open: [PlannerItem] }>()
const { items } = useWorkspace()
const query = ref('')
const active = ref(0)
const listId = useId()
const input = ref<HTMLInputElement>()
const results = computed(() => searchNotebook(items.value, query.value))
watch(results, () => (active.value = 0))
// The dialog moves focus once it is shown, so focus the field after it.
onMounted(() => setTimeout(() => input.value?.focus(), 50))
const icons = { course: BookOpen, courseLevel: BookOpen, courseChapter: BookOpen, courseClass: Users, lessonVisibility: CalendarDays, lesson: CalendarDays, meeting: Users, council: Users, task: CheckSquare, note: StickyNote, board: Monitor, link: Link2 }
function heading({ data }: PlannerItem) {
  const subject = timetableTitle(data)
  return data.lessonTitle && data.lessonTitle !== subject && data.lessonTitle !== data.title
    ? subject + ', ' + data.lessonTitle
    : subject
}
function detail(item: PlannerItem) {
  const { start, group, location, url, kind } = item.data
  if (kind === 'link') {
    return url
  }
  const parts = [
    start && formatDate(start, kind === 'task'
      ? { weekday: 'short', day: 'numeric', month: 'short' }
      : { weekday: 'short', day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }),
    group,
    location
  ].filter(Boolean)
  return parts.length ? parts.join(', ') : kindNames[kind]
}
function move(step: number) {
  if (!results.value.length) {
    return
  }
  active.value = (active.value + step + results.value.length) % results.value.length
  document.getElementById(listId + '-' + active.value)?.scrollIntoView({ block: 'nearest' })
}
function choose(index = active.value) {
  const result = results.value[index]
  if (result) {
    emit('open', result.item)
  }
}
</script>

<template>
  <LatteDialog
    :visible="true"
    title="Rechercher"
    @update:visible="emit('close')"
  >
    <label class="search-field">
      <Search
        :size="18"
        aria-hidden="true"
      />
      <input
        ref="input"
        v-model="query"
        autofocus
        type="text"
        enterkeyhint="search"
        role="combobox"
        aria-label="Rechercher dans le carnet"
        :aria-controls="listId"
        :aria-expanded="results.length > 0"
        :aria-activedescendant="results.length ? listId + '-' + active : undefined"
        placeholder="Un cours, une classe, un devoir, une note…"
        autocomplete="off"
        @keydown.down.prevent="move(1)"
        @keydown.up.prevent="move(-1)"
        @keydown.enter.prevent="choose()"
      >
    </label>
    <ul
      v-if="results.length"
      :id="listId"
      class="search-results"
      role="listbox"
      aria-label="Résultats"
    >
      <li
        v-for="({ item, excerpt }, index) in results"
        :id="listId + '-' + index"
        :key="item.id"
        role="option"
        :aria-selected="index === active"
        :class="{ active: index === active }"
        @mousemove="active = index"
        @click="choose(index)"
      >
        <span class="result-icon"><component
          :is="icons[item.data.kind]"
          :size="17"
          :stroke-width="1.8"
        /></span>
        <span class="result-text">
          <strong>{{ heading(item) }}</strong>
          <small>{{ detail(item) }}</small>
          <small
            v-if="excerpt"
            class="excerpt"
          >{{ excerpt }}</small>
        </span>
      </li>
    </ul>
    <p
      v-else-if="query.trim()"
      class="search-empty"
      role="status"
    >
      Rien ne correspond à « {{ query.trim() }} ». Essayez un autre mot, une classe ou une salle.
    </p>
    <p
      v-else
      class="search-empty"
    >
      Cherchez dans les cours, les événements, le pense-bête et vos liens. Les accents et les majuscules sont ignorés.
    </p>
  </LatteDialog>
</template>

<style scoped lang="scss">
.search-field {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  padding: 0 var(--space-4);
  border: 1px solid var(--control-border);
  border-radius: var(--radius-lg);
  background: var(--page);
  color: var(--muted);

  &:focus-within {
    border-color: var(--roast);
    box-shadow: 0 0 0 3px color-mix(in srgb, var(--caramel) 25%, transparent);
  }

  input {
    flex: 1;
    min-width: 0;
    min-height: 46px;
    border: 0;
    outline: 0;
    background: transparent;
    color: var(--ink);
    font-size: var(--text-body);
  }
}

.search-results {
  display: grid;
  gap: 2px;
  max-height: min(55svh, 460px);
  margin: 0 calc(-1 * var(--space-2));
  padding: 0 var(--space-2);
  overflow: auto;
  list-style: none;
}

li {
  display: flex;
  align-items: flex-start;
  gap: var(--space-3);
  padding: var(--space-3);
  border-radius: var(--radius-md);
  cursor: pointer;

  &.active {
    background: var(--foam);
  }
}

.result-icon {
  flex: none;
  display: grid;
  place-items: center;
  width: 32px;
  height: 32px;
  border-radius: var(--radius-md);
  background: var(--panel-tint);
  border: 1px solid var(--line);
  color: var(--roast);
}

.result-text {
  display: grid;
  gap: 2px;
  min-width: 0;

  strong {
    font-weight: var(--weight-semibold);
    overflow-wrap: anywhere;
  }

  small {
    color: var(--muted);
    font-size: var(--text-sm);
    overflow-wrap: anywhere;
  }

  .excerpt {
    color: var(--roast);
    font-style: italic;
  }
}

.search-empty {
  margin: var(--space-1) 2px;
  color: var(--muted);
  font-size: var(--text-md);
  line-height: 1.5;
}
</style>
