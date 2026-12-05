<script setup lang="ts">
import { CalendarClock, Maximize2, X } from '@lucide/vue'
import type { CSSProperties } from 'vue'

const props = defineProps<{
  title: string
  projected: boolean
  empty: boolean
  background?: CSSProperties
  photo?: { page: string, credit: string }
}>()
defineEmits<{ toggle: [] }>()

const viewport = useTemplateRef('viewport')
const action = useTemplateRef('action')
const dimensions = ref({ width: 1280, height: 720 })
const scale = ref(1)
let observer: ResizeObserver | undefined

/** Lay out the board at presentation size. Only its final rendering is scaled to fit the preview. */
function measure() {
  const host = viewport.value
  if (!host || !host.clientWidth) return
  const display = document.fullscreenEnabled && typeof document.documentElement.requestFullscreen === 'function' ? window.screen : undefined
  const width = display?.width || window.innerWidth
  const height = display?.height || window.innerHeight
  dimensions.value = { width, height }
  scale.value = props.projected
    ? Math.min(host.clientWidth / width, host.clientHeight / height)
    : host.clientWidth / width
}
onMounted(() => {
  measure()
  observer = new ResizeObserver(measure)
  observer.observe(viewport.value!)
  window.addEventListener('resize', measure)
})
onUnmounted(() => {
  observer?.disconnect()
  window.removeEventListener('resize', measure)
})
defineExpose({ focusAction: () => action.value?.focus({ preventScroll: true }) })
</script>

<template>
  <div
    ref="viewport"
    class="board-shell light-surface"
    :class="{ presenting: projected }"
    :style="{ aspectRatio: dimensions.width + ' / ' + dimensions.height }"
  >
    <div
      class="board-scene"
      :style="{
        ...background,
        '--board-vw': dimensions.width / 100 + 'px',
        '--board-vh': dimensions.height / 100 + 'px',
        '--board-scale': scale,
      }"
    >
      <div class="board-title">
        <CalendarClock :size="24" />
        <component :is="projected ? 'h1' : 'h2'">
          {{ title || 'Écran de classe' }}
        </component>
        <button
          ref="action"
          class="button"
          :aria-label="projected ? 'Quitter la projection' : 'Projeter'"
          :disabled="empty && !projected"
          @click="$emit('toggle')"
        >
          <component
            :is="projected ? X : Maximize2"
            :size="18"
          />
          <span>{{ projected ? 'Quitter la projection' : 'Projeter' }}</span>
        </button>
      </div>
      <div class="board-stage">
        <slot />
      </div>
      <a
        v-if="photo"
        class="board-credit"
        :href="photo.page"
        target="_blank"
        rel="noopener noreferrer"
      >{{ photo.credit }}</a>
    </div>
  </div>
</template>

<style scoped lang="scss">
.board-shell {
  position: relative;
  width: 100%;
  overflow: hidden;
  border-radius: 12px;
  background: var(--board-green);
  color: var(--page);

  &.presenting {
    height: 100%;
    border-radius: 0;
  }
}

.board-scene {
  --photo-shade: color-mix(in srgb, var(--shadow) 65%, transparent);
  --artwork-shade: color-mix(in srgb, var(--shadow) 22%, transparent);
  --board-vmin: min(var(--board-vw), var(--board-vh));

  position: absolute;
  top: 50%;
  left: 50%;
  width: calc(100 * var(--board-vw));
  height: calc(100 * var(--board-vh));
  transform: translate(-50%, -50%) scale(var(--board-scale));
  display: flex;
  flex-direction: column;
  gap: clamp(.5rem, calc(1.4 * var(--board-vmin)), 1rem);
  padding: clamp(.75rem, calc(2 * var(--board-vmin)), 1.75rem);
  container: board-scene / size;
  background: var(--board-green);
  background-image: radial-gradient(color-mix(in srgb, var(--page) 9%, transparent) .75px, transparent .75px);
  background-size: 14px 14px;
}

.board-title {
  padding-inline: max(.5rem, env(safe-area-inset-left)) max(.5rem, env(safe-area-inset-right));

  :is(h1, h2) {
    flex: 1;
    min-width: 0;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
    line-height: 1.15;
    font-size: clamp(1.5rem, calc(3.2 * var(--board-vmin)), 2.4rem);
  }

  .button {
    flex-shrink: 0;
    background: var(--foam);
    padding-inline: 1rem;
  }
}

.board-stage {
  display: flex;
  flex: 1;
  flex-direction: column;
  min-height: 0;
  container: board-stage / size;
}

.board-credit {
  align-self: start;
  max-width: 100%;
  padding: .25rem .55rem;
  border-radius: 5px;
  background: var(--board-caption);
  color: var(--board-caption-ink);
  font-size: .8rem;
  overflow-wrap: anywhere;
}

@container board-scene (max-width: 28rem) {
  .board-title > svg {
    display: none;
  }

  .board-title .button {
    width: 42px;
    height: 42px;
    padding: 0;

    span {
      display: none;
    }
  }
}
</style>
