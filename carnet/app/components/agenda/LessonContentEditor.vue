<script setup lang="ts">
import {
  Bold, ChevronDown, Heading1, Heading2, Heading3, Italic, List, ListOrdered, Pilcrow, Redo2, RemoveFormatting,
  Strikethrough, Subscript, Superscript, TextAlignCenter, TextAlignEnd, TextAlignJustify, TextAlignStart, Underline, Undo2
} from '@lucide/vue'
import Menu from 'openvue/menu'
import type { LessonFormat, LessonToolbar, mountLessonEditor } from '~/utils/lesson-editor'
import { alignments, documentText, type TextOp } from '#shared/lesson-document'
import 'prosemirror-view/style/prosemirror.css'

const props = withDefaults(defineProps<{
  /** Stored lesson content, also used when an external revision arrives. */
  initial: TextOp[]
  /** Only replace the document on an explicit refresh, never on a typing echo. */
  revision?: number
  readOnly?: boolean
  label?: string
}>(), { label: 'Contenu de la séance' })
const emit = defineEmits<{ change: [string, TextOp[]] }>()
const tools = {
  emphasis: [
    { format: 'bold', label: 'Gras', icon: Bold },
    { format: 'italic', label: 'Italique', icon: Italic },
    { format: 'underline', label: 'Souligné', icon: Underline },
    { format: 'strike', label: 'Barré', icon: Strikethrough }
  ],
  script: [
    { format: 'super', label: 'Exposant', icon: Superscript },
    { format: 'sub', label: 'Indice', icon: Subscript }
  ],
  lists: [
    { format: 'bullet', label: 'Liste à puces', icon: List },
    { format: 'ordered', label: 'Liste numérotée', icon: ListOrdered }
  ]
} as const
const toolRows = [['emphasis', 'script'], ['lists']] as const
const expanded = ref(false)
const moreId = useId()
const moreLabel = computed(() => expanded.value ? 'Masquer les outils supplémentaires' : 'Afficher plus d’outils')
const actions = [
  { format: 'clear', label: 'Effacer les styles du texte', icon: RemoveFormatting },
  { format: 'undo', label: 'Annuler la dernière modification', icon: Undo2 },
  { format: 'redo', label: 'Rétablir la dernière modification', icon: Redo2 }
] as const
const host = useTemplateRef('host')
const toolbar = shallowRef<LessonToolbar>()
const headings = useTemplateRef('headings')
const alignment = useTemplateRef('alignment')
const levels = [
  { label: 'Texte normal', glyph: Pilcrow },
  { label: 'Titre', glyph: Heading1 },
  { label: 'Intertitre', glyph: Heading2 },
  { label: 'Sous-titre', glyph: Heading3 }
].map((item, level) => ({ ...item, command: () => format({ level }) }))
const positions = [
  { label: 'Aligner à gauche', glyph: TextAlignStart },
  { label: 'Centrer', glyph: TextAlignCenter },
  { label: 'Aligner à droite', glyph: TextAlignEnd },
  { label: 'Justifier', glyph: TextAlignJustify }
].map((item, index) => ({ ...item, command: () => format({ align: alignments[index]! }) }))
const heading = computed(() => levels[toolbar.value?.level || 0])
const position = computed(() => positions[alignments.indexOf(toolbar.value?.align || 'left')])
let editor: ReturnType<typeof mountLessonEditor> | undefined
function format(action: LessonFormat) {
  editor?.format(action)
}
onMounted(async () => {
  const { mountLessonEditor } = await import('~/utils/lesson-editor')
  if (host.value) {
    editor = mountLessonEditor(
      host.value,
      props.initial,
      props,
      ops => emit('change', documentText(ops), ops),
      (state) => {
        toolbar.value = state
      }
    )
  }
})
watch(() => props.revision, () => editor?.refresh(props.initial))
watch([() => props.label, () => props.readOnly], () => editor?.updateOptions())
onBeforeUnmount(() => editor?.destroy())
</script>

<template>
  <div class="lesson-prose">
    <div class="field-label prose-label">
      {{ label }}
    </div>
    <div class="editor-frame">
      <div
        v-if="!readOnly"
        class="format-tools"
        role="group"
        aria-label="Mise en forme"
      >
        <div
          v-for="(row, index) in toolRows"
          :id="index === 1 ? moreId : undefined"
          :key="index"
          class="tool-row"
          :class="{ 'extra-tools': index === 1, expanded }"
        >
          <Button
            v-if="index === 0"
            class="style-picker"
            type="button"
            variant="text"
            aria-haspopup="menu"
            aria-label="Style de paragraphe"
            title="Style de paragraphe"
            :disabled="toolbar?.inList"
            @mousedown.prevent
            @click="headings?.toggle($event)"
          >
            <template #icon>
              <component
                :is="heading?.glyph"
                :size="17"
                aria-hidden="true"
              />
              <span>{{ heading?.label }}</span>
              <ChevronDown
                :size="13"
                aria-hidden="true"
              />
            </template>
          </Button>
          <div
            v-if="index === 1"
            class="tool-group paint-group"
          >
            <LessonColorPicker
              v-for="paint in (['color', 'background'] as const)"
              :key="paint"
              :paint="paint"
              :value="toolbar?.[paint]"
              @choose="format({ paint, shade: $event })"
            />
          </div>
          <div
            v-for="kind in row"
            :key="kind"
            class="tool-group"
          >
            <Button
              v-for="tool in tools[kind]"
              :key="tool.format"
              type="button"
              variant="text"
              :aria-label="tool.label"
              :title="tool.label"
              :disabled="kind === 'lists' && !!toolbar?.level"
              :aria-pressed="toolbar?.active.includes(tool.format)"
              @mousedown.prevent
              @click="format(tool.format)"
            >
              <template #icon>
                <component
                  :is="tool.icon"
                  :size="17"
                  aria-hidden="true"
                />
              </template>
            </Button>
            <Button
              v-if="kind === 'lists'"
              class="align-picker"
              type="button"
              variant="text"
              aria-label="Alignement"
              aria-haspopup="menu"
              title="Alignement"
              @mousedown.prevent
              @click="alignment?.toggle($event)"
            >
              <template #icon>
                <component
                  :is="position?.glyph"
                  :size="17"
                  aria-hidden="true"
                />
                <ChevronDown
                  :size="13"
                  aria-hidden="true"
                />
              </template>
            </Button>
          </div>
          <Button
            v-if="index === 0"
            class="more-tools"
            variant="text"
            type="button"
            :aria-label="moreLabel"
            :title="moreLabel"
            :aria-controls="moreId"
            :aria-expanded="expanded"
            @mousedown.prevent
            @click="expanded = !expanded"
          >
            <template #icon>
              <ChevronDown
                :size="17"
                aria-hidden="true"
              />
            </template>
          </Button>
          <div
            v-else
            class="tool-group history"
          >
            <Button
              v-for="action in actions"
              :key="action.format"
              type="button"
              variant="text"
              :aria-label="action.label"
              :title="action.label"
              :disabled="(action.format === 'undo' && !toolbar?.canUndo) || (action.format === 'redo' && !toolbar?.canRedo)"
              @mousedown.prevent
              @click="format(action.format)"
            >
              <template #icon>
                <component
                  :is="action.icon"
                  :size="17"
                  aria-hidden="true"
                />
              </template>
            </Button>
          </div>
        </div>
        <Menu
          ref="headings"
          popup
          aria-label="Style de paragraphe"
          :model="levels"
        >
          <template #itemicon="{ item }">
            <component
              :is="item.glyph"
              :size="16"
              aria-hidden="true"
            />
          </template>
        </Menu>
        <Menu
          ref="alignment"
          popup
          aria-label="Alignement"
          :model="positions"
        >
          <template #itemicon="{ item }">
            <component
              :is="item.glyph"
              :size="16"
              aria-hidden="true"
            />
          </template>
        </Menu>
      </div>
      <div ref="host" />
    </div>
  </div>
</template>

<style scoped lang="scss">
.prose-label {
  margin-block-end: var(--space-2);
}

.editor-frame {
  container-type: inline-size;
  overflow: hidden;
  border: 1px solid var(--control-border);
  border-radius: var(--radius-md);
  background: var(--page);

  &:has([role='textbox']:focus-visible) {
    outline: var(--focus-ring);
    outline-offset: var(--focus-offset);
  }

  :deep([role='textbox']) {
    min-height: 7rem;
    max-height: 45vh;
    overflow-y: auto;
    padding: var(--space-3);
    outline: none;

    p, h1, h2, h3, ul, ol {
      margin: 0;
      line-height: 1.55;
    }

    h1, h2, h3 {
      font-family: inherit;
      font-weight: var(--weight-bold);
      letter-spacing: normal;
    }

    .lesson-color {
      color: var(--shade);
      color: light-dark(var(--shade), color-mix(in srgb, var(--shade) 55%, white));
    }

    .lesson-background {
      background-color: var(--shade);
      border-radius: 2px;

      .lesson-color {
        color: var(--shade);
      }
    }

    h1 {
      font-size: var(--text-2xl);
    }

    h2 {
      font-size: var(--text-xl);
    }

    h3 {
      font-size: var(--text-lg);
    }

    ul, ol {
      padding-inline-start: var(--space-6);
    }
  }
}

.format-tools, .tool-row, .tool-group {
  display: flex;
  align-items: center;
  gap: var(--space-1);
}

.format-tools {
  padding: var(--space-1);
  background: var(--paper);
  border-bottom: 1px solid var(--line);

  .icon-button, :deep(.paint-tool) {
    width: var(--space-8);
    height: var(--space-8);

    &[aria-pressed='true'], &[aria-expanded='true'] {
      background: var(--accent-tint);
      box-shadow: inset 0 0 0 1px var(--accent-light);
      color: var(--espresso);
    }
  }

  .style-picker, .align-picker {
    width: auto;
    gap: var(--space-1);
    padding-inline: var(--space-1);
    font-size: var(--text-md);
  }

  .style-picker span {
    width: 6rem;
    text-align: start;
  }

  .more-tools {
    display: none;
  }

  .extra-tools {
    flex: 1;
  }

  .history, .more-tools {
    margin-inline-start: auto;
  }
}

.tool-group::before {
  content: '';
  height: 1.15rem;
  width: 1px;
  background: var(--line);
}

@container (36rem <= width < 44rem) or (width < 27rem) {
  .format-tools .style-picker span {
    display: none;
  }

  .format-tools, .tool-row, .tool-group {
    gap: 2px;
  }
}

// Keep common marks in place when the secondary tools unfold, including
// in the narrow editor beside the timetable on a desktop.
@container (width < 36rem) {
  .format-tools {
    display: grid;

    .more-tools {
      display: inline-flex;

      &[aria-expanded='true'] svg {
        transform: rotate(180deg);
      }

      @media (prefers-reduced-motion: no-preference) {
        svg {
          transition: transform 150ms ease-out;
        }
      }
    }

    .extra-tools {
      padding-top: var(--space-1);
      border-top: 1px solid var(--line);

      &:not(.expanded) {
        display: none;
      }
    }

    .paint-group::before {
      display: none;
    }
  }

  .tool-row {
    justify-content: space-between;
  }
}

@container (width < 20rem) {
  .format-tools {
    .icon-button, :deep(.paint-tool) {
      width: min(2rem, 11cqi);
      padding-inline: 0;
    }

    .style-picker svg:last-child, .align-picker svg:last-child {
      display: none;
    }
  }

  .tool-row, .tool-group {
    gap: 0;
  }
}
</style>
