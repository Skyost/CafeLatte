<script setup lang="ts">
import { ClipboardCopy, ClipboardPaste } from '@lucide/vue'

const props = defineProps<{
  source?: string
  readOnly: boolean
  disabled: boolean
  feedback: string
}>()
defineEmits<{ copy: [], paste: [] }>()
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
        <button
          v-if="!readOnly"
          type="button"
          class="text-button"
          aria-label="Coller le contenu"
          :title="pasteHint"
          :disabled="disabled || source === undefined"
          @click="$emit('paste')"
        >
          <ClipboardPaste :size="15" />Coller
        </button>
      </div>
    </div>
    <small role="status">{{ feedback }}</small>
  </div>
</template>

<style scoped lang="scss">
.content-heading,
.content-actions {
  display: flex;
  align-items: center;
  gap: .35rem;
}

.content-heading {
  justify-content: space-between;
  flex-wrap: wrap;
  gap: .35rem 1rem;
}

.content-actions .text-button {
  display: inline-flex;
  align-items: center;
  gap: .4rem;
  padding: .45rem .55rem;
}

.content-toolbar small {
  display: block;
  color: var(--muted);

  &:not(:empty) {
    margin-top: .4rem;
  }
}
</style>
