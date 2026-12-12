<script setup lang="ts">
import { FolderOpen } from '@lucide/vue'
import { assignmentsOf } from '#shared/assignments'
import { timetableTitle } from '#shared/planner'
import type { PlannerItem } from '~/composables/useWorkspace'
import { hour } from '~/utils/planner'

const props = defineProps<{ lesson?: { item: PlannerItem, current: boolean }, projected?: boolean }>()
const emit = defineEmits<{ open: [PlannerItem] }>()
const data = computed(() => props.lesson?.item.data)
const timeRange = computed(() => {
  if (!data.value?.start) {
    return ''
  }
  return hour(data.value.start) + (data.value.end ? ' – ' + hour(data.value.end) : '')
})
const heading = computed(() => data.value?.lessonTitle?.trim())
const subject = computed(() => data.value ? timetableTitle(data.value) : '')
const homework = computed(() => data.value ? assignmentsOf(data.value).map(row => row.text.trim()).filter(Boolean) : [])
</script>

<template>
  <div
    v-if="!data"
    class="lesson empty"
  >
    <p>Aucune autre séance aujourd’hui.</p>
    <small v-if="!projected">Le module affiche la séance en cours, ou la suivante de la journée.</small>
  </div>
  <article
    v-else
    class="lesson"
  >
    <LatteMetadata
      class="when"
      :items="{ time: timeRange, group: data.group }"
    >
      <span>{{ lesson?.current ? 'En cours' : 'Ensuite' }}</span>
    </LatteMetadata>
    <strong>{{ heading || subject }}</strong>
    <span
      v-if="heading && subject"
      class="when"
    >{{ subject }}</span>
    <p
      v-if="data.content?.trim()"
      class="content"
    >
      {{ data.content.trim() }}
    </p>
    <section
      v-if="homework.length"
      class="homework"
    >
      <h4>Travail à faire</h4>
      <ul>
        <li
          v-for="(text, index) in homework"
          :key="index"
        >
          {{ text }}
        </li>
      </ul>
    </section>
    <Button
      v-if="lesson"
      variant="outlined"
      class="open-lesson"
      type="button"
      @click="emit('open', lesson.item)"
    >
      <FolderOpen
        :size="15"
        aria-hidden="true"
      />Ouvrir
    </Button>
  </article>
</template>

<style scoped lang="scss">
.lesson {
  display: grid;
  justify-items: center;
  gap: .35em;
  width: 100%;
  max-width: 46ch;
  color: var(--ink);
  font-size: var(--module-text);
  overflow-wrap: anywhere;

  strong {
    font: 700 calc(var(--module-text) * 1.45) / 1.1 var(--display);
    text-wrap: balance;
  }

  &.empty p {
    color: var(--module-label);
  }

  small {
    font-size: var(--module-caption);
    color: var(--module-label);
  }
}

.open-lesson {
  min-height: 2rem;
  padding: .25em .75em;
  font-size: var(--module-caption);
}

.when {
  justify-content: center;
  font-size: var(--module-caption);
  color: var(--module-label);
}

.content {
  display: -webkit-box;
  margin: .2em 0 0;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 4;
  line-clamp: 4;
  overflow: hidden;
  white-space: pre-line;
  text-align: center;
}

.homework {
  justify-self: stretch;
  margin-top: .35em;
  padding: .5em .75em;
  border-radius: var(--radius-md);
  background: color-mix(in srgb, var(--page) 70%, transparent);
  text-align: start;

  h4 {
    margin: 0 0 .2em;
    font: 600 var(--module-caption) var(--sans);
    color: var(--module-label);
  }

  ul {
    display: grid;
    gap: .2em;
    margin: 0;
    padding-inline-start: 1.1em;
  }
}

// Short modules of a free layout keep the essentials: the title, then the homework.
@container (max-height: 16rem) {
  .content,
  .when + strong + .when {
    display: none;
  }
}

@container (max-height: 12rem) {
  .lesson {
    gap: .15em;
  }

  .homework {
    display: flex;
    flex-wrap: wrap;
    align-items: baseline;
    gap: 0 .5em;
    margin-top: .15em;
    padding: .15em .6em;

    h4 {
      margin: 0;
    }

    ul {
      display: flex;
      gap: 0 .5em;
      padding: 0;
      list-style: none;
    }
  }
}

@container (max-height: 8rem) {
  .homework {
    display: none;
  }
}
</style>
