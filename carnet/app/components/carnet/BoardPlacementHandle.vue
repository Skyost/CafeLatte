<script setup lang="ts">
import { Move, Scaling } from '@lucide/vue'
import { adjustFrame, type BoardFrame } from '#shared/board-layout'

const props = defineProps<{ frame: BoardFrame, canvas?: HTMLElement, resize?: boolean, label: string }>()
const emit = defineEmits<{ change: [BoardFrame] }>()
const title = computed(() => (props.resize ? 'Redimensionner ' : 'Déplacer ') + props.label)
let drag: { pointer: number, frame: BoardFrame, x: number, y: number, area: DOMRect } | undefined
const active = ref(false)

function start(event: PointerEvent) {
  if (!props.canvas || drag || event.button !== 0) return
  const button = event.currentTarget as HTMLButtonElement
  button.focus({ preventScroll: true })
  button.setPointerCapture(event.pointerId)
  drag = {
    pointer: event.pointerId,
    frame: props.frame,
    x: event.clientX,
    y: event.clientY,
    area: props.canvas.getBoundingClientRect()
  }
  active.value = true
}
function move(event: PointerEvent) {
  if (!drag || drag.pointer !== event.pointerId) return
  emit('change', adjustFrame(drag.frame, (event.clientX - drag.x) * 1000 / drag.area.width,
    (event.clientY - drag.y) * 1000 / drag.area.height, !!props.resize))
}
function end(event: PointerEvent, cancel = false) {
  if (!drag || event.pointerId !== drag.pointer) return
  if (cancel) emit('change', drag.frame)
  drag = undefined
  active.value = false
}
function keyboard(event: KeyboardEvent) {
  if (event.key === 'Escape' && drag) {
    emit('change', drag.frame)
    drag = undefined
    active.value = false
    return
  }
  const step = event.shiftKey ? 50 : 10
  const delta: Record<string, [number, number]> = {
    ArrowLeft: [-step, 0], ArrowRight: [step, 0], ArrowUp: [0, -step], ArrowDown: [0, step]
  }
  const offset = delta[event.key]
  if (offset) {
    event.preventDefault()
    emit('change', adjustFrame(props.frame, ...offset, !!props.resize))
  }
}
</script>

<template>
  <button
    type="button"
    class="placement-handle"
    :class="{ resize, active }"
    :title="title + ' · Utilisez aussi les flèches du clavier'"
    :aria-label="title"
    @pointerdown.prevent="start"
    @pointermove="move"
    @pointerup="end($event)"
    @pointercancel="end($event, true)"
    @lostpointercapture="end($event, true)"
    @keydown="keyboard"
  >
    <component
      :is="resize ? Scaling : Move"
      :size="15"
      aria-hidden="true"
    />
  </button>
</template>

<style scoped lang="scss">
.placement-handle {
  position: absolute;
  inset: 3px auto auto 3px;
  z-index: 1;
  display: grid;
  place-items: center;
  width: 28px;
  height: 28px;
  background: var(--page);
  color: var(--roast);
  border: 1px solid var(--control-border);
  border-radius: 7px;
  touch-action: none;
  cursor: grab;

  &.active {
    cursor: grabbing;
  }

  &.resize {
    inset: auto 3px 3px auto;
    cursor: nwse-resize;
  }

  &:is(:hover, :focus-visible, .active) {
    background: var(--espresso);
    color: var(--page);
  }
}
</style>
