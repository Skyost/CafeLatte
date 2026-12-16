<script setup lang="ts">
import Menu from 'openvue/menu'
import { ChevronDown, ClipboardCopy, ClipboardPaste } from '@lucide/vue'
import { pasteMenuItems } from '~/utils/event-clipboard'
import type { EventPasteAction } from '~/utils/event-content'

const props = defineProps<{
  source?: string
  readOnly: boolean
  canSend?: boolean
  disabled: boolean
  feedback: string
}>()
const emit = defineEmits<{ copy: [], paste: [action: EventPasteAction] }>()
const options = useTemplateRef('options')
const optionsId = useId()
const expanded = ref(false)
const pasteDisabled = computed(() => props.readOnly || props.disabled || props.source === undefined)
const choices = computed(() => pasteMenuItems('Coller à la suite', pasteDisabled.value, !!props.canSend, action => emit('paste', action)))
const pasteHint = computed(() => {
  if (props.source === undefined) {
    return 'Copiez d’abord le contenu d’un événement'
  }
  return props.source ? 'Ajouter le contenu de « ' + props.source + ' » à la suite' : 'Ajouter le contenu copié à la suite'
})
</script>

<template>
  <div class="content-toolbar">
    <div class="content-heading">
      <slot />
      <div class="content-actions">
        <Button
          type="button"
          variant="link"
          aria-label="Copier le contenu"
          title="Copier le contenu"
          :disabled="disabled"
          @click="$emit('copy')"
        >
          <ClipboardCopy :size="15" />Copier
        </Button>
        <div
          v-if="!readOnly"
          class="paste-actions"
        >
          <Button
            type="button"
            variant="link"
            aria-label="Coller le contenu"
            :title="pasteHint"
            :disabled="pasteDisabled"
            @click="emit('paste', { replace: false, send: false })"
          >
            <ClipboardPaste :size="15" />Coller
          </Button>
          <Button
            type="button"
            variant="link"
            class="paste-options"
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
          </Button>
          <Menu
            :id="optionsId"
            ref="options"
            popup
            aria-label="Options de collage"
            :model="choices"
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
  gap: var(--space-1);
}

.content-heading {
  justify-content: space-between;
  gap: var(--space-1) var(--space-4);
}

.content-actions .text-button {
  display: inline-flex;
  align-items: center;
  gap: var(--space-2);
  padding: var(--space-2);
}

.paste-actions {
  display: inline-flex;
  align-items: center;

  .paste-options {
    border-inline-start: 1px solid var(--line);
    border-radius: 0 var(--radius-xs) var(--radius-xs) 0;
    padding-inline: var(--space-1);
  }
}

.content-toolbar small {
  display: block;
  color: var(--muted);

  &:not(:empty) {
    margin-top: var(--space-2);
  }
}
</style>
