<script setup lang="ts">
import { CalendarDays } from '@lucide/vue'
import { formatDate } from '~/utils/planner'

const props = defineProps<{ date: Date }>()
const canvas = ref<HTMLCanvasElement>()
function draw() {
  const el = canvas.value
  const ctx = el?.getContext('2d')
  if (!el || !ctx) {
    return
  }
  const box = el.getBoundingClientRect()
  if (!box.width || !box.height) {
    return
  }
  const ratio = Math.max(1, window.devicePixelRatio || 1)
  el.width = box.width * ratio
  el.height = box.height * ratio
  ctx.scale(el.width / 420, el.height / 290)
  const theme = getComputedStyle(el)
  const chalk = theme.getPropertyValue('--on-chrome').trim()
  const accent = theme.getPropertyValue('--caramel').trim()
  ctx.strokeStyle = chalk
  ctx.globalAlpha = 0.72
  ctx.lineWidth = 1.6
  function path(points: number[][], dash: number[] = []) {
    ctx!.setLineDash(dash)
    ctx!.beginPath()
    points.forEach(([x, y], index) => (index ? ctx!.lineTo(x!, y!) : ctx!.moveTo(x!, y!)))
    ctx!.stroke()
  }
  const a = [54, 230],
    b = [313, 199],
    c = [198, 42]
  ctx.fillStyle = chalk
  ctx.globalAlpha = 0.06
  ctx.beginPath()
  ctx.moveTo(54, 230)
  ctx.lineTo(313, 199)
  ctx.lineTo(198, 42)
  ctx.closePath()
  ctx.fill()
  ctx.globalAlpha = 0.72
  path([a, c, b, a])
  path(
    [
      [35, 233],
      [380, 191]
    ],
    [3, 7]
  )
  path([c, [218, 210]], [4, 5])
  ctx.setLineDash([])
  ctx.globalAlpha = 1
  ctx.strokeStyle = accent
  ctx.beginPath()
  ctx.arc(54, 230, 38, -0.925, -0.115)
  ctx.stroke()
  path([
    [216, 198],
    [228, 196.5],
    [230, 208]
  ])
  for (const [x, y] of [a, b, c]) {
    ctx.fillStyle = chalk
    ctx.beginPath()
    ctx.arc(x!, y!, 3, 0, Math.PI * 2)
    ctx.fill()
  }
  ctx.font = 'italic 21px Georgia'
  ctx.fillStyle = chalk
  ctx.fillText('A', 38, 251)
  ctx.fillText('B', 321, 216)
  ctx.fillText('C', 192, 30)
  ctx.fillStyle = accent
  ctx.font = 'italic 16px Georgia'
  ctx.fillText('α', 96, 210)
}
let obs: ResizeObserver | undefined
onMounted(() => {
  draw()
  obs = new ResizeObserver(draw)
  if (canvas.value) {
    obs.observe(canvas.value)
  }
})
onUnmounted(() => obs?.disconnect())
</script>

<template>
  <div
    class="carnet-cover"
    aria-hidden="true"
  >
    <div class="cover-binding" />
    <div class="cover-date">
      <CalendarDays :size="22" /><span>{{ formatDate(props.date, { weekday: 'long' }) }}</span>
    </div>
    <div class="cover-day">
      {{ formatDate(props.date, { day: 'numeric', month: 'long' }) }}
    </div>
    <div class="chalk-grid">
      <canvas ref="canvas" />
    </div>
    <div class="ruler">
      <span
        v-for="(_, mark) in 10"
        :key="mark"
      >{{ mark }}</span>
    </div>
    <div class="paper-corner" />
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.carnet-cover {
  position: relative;
  min-height: 515px;
  overflow: hidden;
  border-radius: var(--radius-lg) 2px 2px var(--radius-lg);
  color: var(--on-chrome);
  background-color: var(--chrome-raised);
  background-image: repeating-linear-gradient(105deg, transparent 0 2px, color-mix(in srgb, var(--shadow) 7%, transparent) 3px 4px);
  border-right: 2px solid var(--chrome);
  padding: 45px var(--space-10) 65px 57px;
}

.cover-binding {
  position: absolute;
  left: 13px;
  inset-block: 0;
  width: 6px;
  border-left: 1px solid color-mix(in srgb, var(--on-chrome-muted) 27%, transparent);
  border-right: 1px solid var(--chrome);
}

.cover-date {
  display: flex;
  align-items: center;
  gap: var(--space-3);
  color: var(--on-chrome-muted);
  font-weight: var(--weight-medium);
}

.cover-day {
  font: 400 clamp(2.8rem, 4.6vw, 4rem) / 1.1 var(--serif);
  margin-top: 2px;
  letter-spacing: -0.05em;
}

.chalk-grid {
  position: absolute;
  inset: 37% 8% 8% 7%;
  background-image:
    linear-gradient(color-mix(in srgb, var(--on-chrome-muted) 5%, transparent) 1px, transparent 1px), linear-gradient(90deg, color-mix(in srgb, var(--on-chrome-muted) 5%, transparent) 1px, transparent 1px);
  background-size: 20px 20px;
  mask-image: linear-gradient(transparent, currentcolor 9%, currentcolor 90%, transparent);

  canvas {
    width: 100%;
    height: 100%;
    display: block;
  }
}

.ruler {
  height: 52px;
  width: 65%;
  position: absolute;
  bottom: 12%;
  right: -16%;
  transform: rotate(-28deg);
  background: var(--caramel);
  border: 1px solid var(--crema);
  box-shadow: 0 4px 8px color-mix(in srgb, var(--shadow) 40%, transparent);
  display: flex;
  color: var(--chrome);
  font-size: 10px;
  font-variant-numeric: tabular-nums;
  border-radius: 2px;

  span {
    position: relative;
    flex: 1;
    padding-top: 1.3em;
    text-align: center;

    &::before {
      content: '';
      position: absolute;
      inset: 0 auto auto 50%;
      width: 100%;
      height: 1em;
      background:
        linear-gradient(currentcolor 0 0) left top / 1px 100% no-repeat,
        linear-gradient(90deg, currentcolor 1px, transparent 1px) left top / 20% 0.55em repeat-x;
    }

    &:last-child::before {
      width: 1px;
    }
  }
}

.paper-corner {
  position: absolute;
  top: 0;
  right: 0;
  width: 46px;
  height: 5px;
  background: var(--caramel);
}

@media (width <= #{$lg}) {
  .carnet-cover {
    padding-left: var(--space-10);
  }
}

@media (width <= #{$compact}) {
  .carnet-cover {
    min-height: 142px;
    border-right: 0;
    border-bottom: 2px solid var(--chrome);
    border-radius: var(--radius-lg) 17px 0 0;
    padding: var(--space-8) var(--space-8) var(--space-6);
  }

  .cover-date {
    font-size: var(--text-sm);
    gap: var(--space-2);

    svg {
      width: 16px;
    }
  }

  .cover-day {
    font-size: clamp(2rem, 6.5vw, 2.7rem);
    max-width: 65%;
  }

  .chalk-grid {
    inset: 0 -2% 0 55%;
  }

  .ruler {
    width: 31%;
    height: 26px;
    bottom: 22%;
    right: -7%;
    font-size: 6px;
  }

  .cover-binding {
    left: 9px;
    width: 5px;
  }
}
</style>
