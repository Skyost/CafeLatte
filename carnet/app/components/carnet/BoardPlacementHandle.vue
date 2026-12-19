<script setup lang="ts">
import { Move, Scaling } from '@lucide/vue'
import { adjustFrame, alignmentTargets, type BoardFrame, type BoardGuides, type BoardWidget, snapFrame } from '#shared/board-layout'

const props = defineProps<{ widget: BoardWidget, widgets: BoardWidget[], snap: boolean, frame: BoardFrame, canvas?: HTMLElement, resize?: boolean, label: string }>()
const emit = defineEmits<{ change: [BoardFrame], guides: [BoardGuides] }>()
const title = computed(() => (props.resize ? 'Redimensionner ' : 'Déplacer ') + props.label)
let drag: { pointer: number, frame: BoardFrame, x: number, y: number, area: DOMRect, targets: ReturnType<typeof alignmentTargets> } | undefined
const active = ref(false)

function start(event: PointerEvent) {
  if (!props.canvas || drag || event.button !== 0) {
    return
  }
  const button = event.currentTarget as HTMLButtonElement
  button.focus({ preventScroll: true })
  button.setPointerCapture(event.pointerId)
  drag = {
    pointer: event.pointerId,
    frame: props.frame,
    x: event.clientX,
    y: event.clientY,
    targets: alignmentTargets(props.widgets.flatMap(other => other.id !== props.widget.id && other.frame ? [other.frame] : [])),
    area: props.canvas.getBoundingClientRect()
  }
  active.value = true
}
function move(event: PointerEvent) {
  if (!drag || drag.pointer !== event.pointerId) {
    return
  }
  const dx = (event.clientX - drag.x) * 1000 / drag.area.width
  const dy = (event.clientY - drag.y) * 1000 / drag.area.height
  const result = props.snap && !event.altKey
    ? snapFrame(drag.frame, dx, dy, !!props.resize, drag.targets, drag.area)
    : { frame: adjustFrame(drag.frame, dx, dy, !!props.resize), guides: {} }
  emit('change', result.frame)
  emit('guides', result.guides)
}
function end(event: PointerEvent, cancel = false) {
  if (!drag || event.pointerId !== drag.pointer) {
    return
  }
  if (cancel) {
    emit('change', drag.frame)
  }
  emit('guides', {})
  drag = undefined
  active.value = false
}
function keyboard(event: KeyboardEvent) {
  if (event.key === 'Escape' && drag) {
    emit('change', drag.frame)
    emit('guides', {})
    drag = undefined
    active.value = false
    return
  }
  const step = event.altKey ? 1 : event.shiftKey ? 50 : 10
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

  // Keep the grab target usable when the preview is scaled down.
  width: calc(28px / var(--board-scale));
  height: calc(28px / var(--board-scale));
  background: var(--page);
  color: var(--roast);
  border: 1px solid var(--control-border);
  border-radius: var(--radius-md);
  touch-action: none;
  cursor: grab;

  @media (pointer: coarse) {
    width: calc(40px / var(--board-scale));
    height: calc(40px / var(--board-scale));
  }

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
