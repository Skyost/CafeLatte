<script setup lang="ts">
import Menu from 'openvue/menu'
import { ChevronDown, ClipboardCopy, ClipboardPaste, Replace } from '@lucide/vue'

const props = defineProps<{
  source?: string
  readOnly: boolean
  disabled: boolean
  feedback: string
}>()
const emit = defineEmits<{ copy: [], paste: [replace: boolean] }>()
const options = useTemplateRef('options')
const optionsId = useId()
const expanded = ref(false)
const pasteDisabled = computed(() => props.readOnly || props.disabled || props.source === undefined)
const choices = computed(() => [
  { label: 'Coller à la suite', glyph: ClipboardPaste, disabled: pasteDisabled.value, command: () => emit('paste', false) },
  { label: 'Coller et remplacer', glyph: Replace, disabled: pasteDisabled.value, command: () => emit('paste', true) }
])
const pasteHint = computed(() => {
  if (props.source === undefined) return 'Copiez d’abord le contenu d’un événement'
  return props.source ? 'Ajouter le contenu de « ' + props.source + ' » à la suite' : 'Ajouter le contenu copié à la suite'
})
</script>

<template>
  <div class="content-toolbar">
    <div class="content-heading">
      <slot />
      <div class="content-actions">
        <button
          type="button"
          class="text-button"
          aria-label="Copier le contenu"
          title="Copier le contenu"
          :disabled="disabled"
          @click="$emit('copy')"
        >
          <ClipboardCopy :size="15" />Copier
        </button>
        <div
          v-if="!readOnly"
          class="paste-actions"
        >
          <button
            type="button"
            class="text-button"
            aria-label="Coller le contenu"
            :title="pasteHint"
            :disabled="pasteDisabled"
            @click="emit('paste', false)"
          >
            <ClipboardPaste :size="15" />Coller
          </button>
          <button
            type="button"
            class="text-button paste-options"
            aria-label="Options de collage"
            title="Options de collage"
            aria-haspopup="menu"
            :aria-expanded="expanded"
            :aria-controls="optionsId"
            :disabled="pasteDisabled"
            @click="options?.toggle($event)"
          >
            <ChevronDown
              :size="15"
              aria-hidden="true"
            />
          </button>
          <Menu
            :id="optionsId"
            ref="options"
            popup
            aria-label="Options de collage"
            :model="choices"
            :pt="{ root: { class: 'agenda-action-menu' } }"
            @show="expanded = true"
            @hide="expanded = false"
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
      </div>
    </div>
    <small role="status">{{ feedback }}</small>
  </div>
</template>

<style scoped lang="scss">
.content-heading,
.content-actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: .35rem;
}

.content-heading {
  justify-content: space-between;
  gap: .35rem 1rem;
}

.content-actions .text-button {
  display: inline-flex;
  align-items: center;
  gap: .4rem;
  padding: .45rem .55rem;
}

.paste-actions {
  display: inline-flex;
  align-items: center;

  .paste-options {
    border-inline-start: 1px solid var(--line);
    border-radius: 0 .3rem .3rem 0;
    padding-inline: .35rem;
  }
}

.content-toolbar small {
  display: block;
  color: var(--muted);

  &:not(:empty) {
    margin-top: .4rem;
  }
}
</style>
