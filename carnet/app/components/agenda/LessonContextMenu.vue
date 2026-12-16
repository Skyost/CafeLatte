<script setup lang="ts">
import { ClipboardCopy } from '@lucide/vue'
import ContextMenu from 'openvue/contextmenu'
import { canSendJournal, journalIsReadOnly } from '#shared/teacher-journal'
import type { PlannerItem } from '#shared/planner'
import { copiedEvent, pasteMenuItems } from '~/utils/event-clipboard'
import type { EventClipboardAction } from '~/utils/event-content'

const emit = defineEmits<{ action: [PlannerItem, EventClipboardAction] }>()
const menu = useTemplateRef('menu')
const lesson = shallowRef<PlannerItem>()
const { mode } = useWorkspace()
let trigger: HTMLElement | undefined
const canPaste = computed(() => copiedEvent.value && !journalIsReadOnly(lesson.value?.data.journalAccess))
function choose(action: EventClipboardAction) {
  if (lesson.value && (action === 'copy' || canPaste.value)) {
    emit('action', lesson.value, action)
  }
}
const actions = computed(() => [
  { label: 'Copier', command: () => choose('copy'), glyph: ClipboardCopy },
  ...pasteMenuItems('Coller', !canPaste.value, mode.value === 'account' && canSendJournal(lesson.value?.data), choose)
])

/** Anchor keyboard invocations to the lesson and mouse invocations to the pointer. */
function show(event: MouseEvent | KeyboardEvent, button: HTMLElement, item: PlannerItem) {
  trigger = button
  lesson.value = item
  if (event instanceof KeyboardEvent) {
    event.preventDefault()
    const bounds = button.getBoundingClientRect()
    button.dispatchEvent(new MouseEvent('contextmenu', { bubbles: true, cancelable: true, clientX: bounds.left, clientY: bounds.bottom, view: window }))
  }
  else {
    menu.value?.show(event)
  }
}
function restoreFocus(event: KeyboardEvent) {
  if (event.key === 'Escape') {
    trigger?.focus()
  }
}
defineExpose({ show })
</script>

<template>
  <ContextMenu
    ref="menu"
    :model="actions"
    aria-label="Actions de la séance"
    :pt="{ root: { onKeydown: restoreFocus } }"
  >
    <template #itemicon="{ item }">
      <component
        :is="item.glyph"
        :size="16"
        aria-hidden="true"
      />
    </template>
  </ContextMenu>
</template>
