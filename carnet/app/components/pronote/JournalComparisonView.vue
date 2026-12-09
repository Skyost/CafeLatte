<script setup lang="ts">
import { BookOpen, ClipboardList } from '@lucide/vue'
import { diffWordsWithSpace } from 'diff'
import type { JournalComparison } from '#shared/journal'
import { documentHtml, documentText, validDocument, type TextOp } from '#shared/lesson-document'

const props = defineProps<{ comparison: JournalComparison }>()
const sides = { local: 'Café Latte', remote: 'PRONOTE' } as const
const sections = computed(() => props.comparison.sections.map(section => ({
  ...section,
  differences: section.differences.map((difference) => {
    const { remote, local } = difference
    // Keep large rewrites readable without making the teacher wait for an expensive diff.
    const changes = typeof local === 'string' && typeof remote === 'string' && local.length + remote.length < 16000
      ? diffWordsWithSpace(remote, local, { maxEditLength: 160 })
      : undefined
    return {
      ...difference,
      highlights: changes && { local: changes.filter(part => !part.removed), remote: changes.filter(part => !part.added) }
    }
  })
})))
function richHtml(ops: TextOp[]) {
  // The serializer escapes text and emits only the notebook's supported formatting tags.
  return validDocument(ops) && documentText(ops) ? documentHtml(ops) : ''
}
</script>

<template>
  <div class="comparison">
    <section
      v-for="section in sections"
      :key="section.field"
    >
      <h4>
        <component
          :is="section.field === 'content' ? BookOpen : ClipboardList"
          :size="16"
          aria-hidden="true"
        />{{ section.field === 'content' ? 'Contenu de la séance' : 'Travail à faire' }}
        <small v-if="comparison.sections.some(other => other.conflict !== section.conflict)">
          {{ section.conflict ? 'À départager' : 'Modification locale' }}
        </small>
      </h4>
      <table v-if="section.differences.length">
        <thead>
          <tr>
            <th
              v-for="(name, side) in sides"
              :key="side"
              scope="col"
            >
              {{ name }}
            </th>
          </tr>
        </thead>
        <tbody
          v-for="difference in section.differences"
          :key="difference.label"
        >
          <tr>
            <th
              colspan="2"
              scope="rowgroup"
            >
              {{ difference.label }}
            </th>
          </tr>
          <tr>
            <td
              v-for="(name, side) in sides"
              :key="side"
              :class="side"
            >
              <small class="mobile-source">{{ name }}</small>
              <template v-if="typeof difference[side] === 'string'">
                <em v-if="!difference[side]">Non renseigné</em>
                <template v-else-if="difference.highlights">
                  <component
                    :is="part.added || part.removed ? 'mark' : 'span'"
                    v-for="(part, index) in difference.highlights[side]"
                    :key="index"
                  >
                    {{ part.value }}
                  </component>
                </template>
                <span v-else>{{ difference[side] }}</span>
              </template>
              <div
                v-else-if="difference[side].length && documentText(difference[side])"
                class="rich-text"
                v-html="richHtml(difference[side])"
              />
              <em v-else>Non renseigné</em>
            </td>
          </tr>
        </tbody>
      </table>
      <p v-else>
        Les deux versions affichées sont identiques.
      </p>
    </section>
  </div>
</template>

<style scoped lang="scss">
.comparison {
  display: grid;
  gap: var(--space-5);
  container-type: inline-size;

  h4 {
    display: flex;
    align-items: center;
    flex-wrap: wrap;
    gap: var(--space-2);
    margin: 0 0 var(--space-2);
    font-size: var(--text-control);
    color: var(--roast-dark);

    small {
      color: var(--muted);
      font-weight: var(--weight-regular);
    }
  }

  table {
    width: 100%;
    table-layout: fixed;
    border-spacing: 0;
    border: 1px solid var(--line);
    border-radius: var(--radius-md);
    overflow: hidden;
    font-size: var(--text-md);
  }

  th, td {
    padding: var(--space-2) var(--space-3);
    text-align: start;
    overflow-wrap: anywhere;
  }

  thead th {
    background: var(--foam);
    color: var(--roast-dark);
    font-weight: var(--weight-bold);

    &:last-child {
      background: var(--panel-tint);
      border-inline-start: 1px solid var(--line);
    }
  }

  tbody th {
    padding-block: var(--space-1);
    color: var(--muted);
    background: var(--paper);
    border-block: 1px solid var(--line);
    font-size: var(--text-sm);
    font-weight: var(--weight-semibold);
  }

  td {
    vertical-align: top;
    line-height: 1.55;
    white-space: pre-wrap;
  }

  .local {
    background: color-mix(in srgb, var(--accent-tint) 35%, var(--page));
  }

  .remote {
    border-inline-start: 1px solid var(--line);

    mark {
      background: color-mix(in srgb, var(--danger) 16%, var(--page));
    }
  }

  mark {
    border-radius: .18rem;
    background: var(--accent-tint);
    color: inherit;
    font-weight: var(--weight-semibold);
  }

  em, .mobile-source {
    color: var(--muted);
  }

  .mobile-source {
    display: none;
  }

  .rich-text {
    :deep(p), :deep(ol), :deep(ul), :deep(h1), :deep(h2), :deep(h3) {
      margin: 0;
    }
  }
}

@container (width < 32rem) {
  table, tbody, tr, td, tbody th {
    display: block;
  }

  thead {
    position: absolute;
    clip-path: inset(50%);
    width: 1px;
    height: 1px;
    overflow: hidden;
  }

  .comparison .mobile-source {
    display: block;
    margin-bottom: .15rem;
    font-weight: var(--weight-semibold);
  }

  .comparison .remote {
    border-inline-start: 0;
    border-block-start: 1px solid var(--line);
  }
}
</style>
