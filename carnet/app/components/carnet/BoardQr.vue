<script setup lang="ts">
import { encode } from 'uqr'
import type { BoardWidget } from '#shared/board-layout'
import { webUrl } from '#shared/lesson-document'

const props = defineProps<{ widget: BoardWidget, projected?: boolean }>()
/** Quiet zone required by readers around the code, in modules. */
const margin = 2
const code = computed(() => {
  if (!webUrl(props.widget.url)) {
    return undefined
  }
  const { size, data } = encode(props.widget.url, { border: 0, ecc: 'M' })
  let path = ''
  data.forEach((row, y) => row.forEach((dark, x) => {
    if (dark) {
      path += `M${x + margin} ${y + margin}h1v1h-1z`
    }
  }))
  return { size: size + margin * 2, path }
})
const host = computed(() => {
  try {
    return new URL(props.widget.url!).host.replace(/^www\./, '')
  }
  catch {
    return ''
  }
})
</script>

<template>
  <div class="qr">
    <a
      v-if="code"
      :href="widget.url"
      target="_blank"
      rel="noopener noreferrer"
      class="code"
    >
      <svg
        :viewBox="`0 0 ${code.size} ${code.size}`"
        role="img"
        :aria-label="'QR code vers ' + host"
        shape-rendering="crispEdges"
      >
        <rect
          :width="code.size"
          :height="code.size"
          rx="1"
        />
        <path :d="code.path" />
      </svg>
    </a>
    <span
      v-if="code"
      class="caption"
    >{{ widget.text?.trim() || host }}</span>
    <span
      v-else
      class="caption"
    >{{ projected ? '' : widget.url ? 'Adresse invalide : elle doit commencer par https://' : 'Choisissez un lien ci-dessous.' }}</span>
  </div>
</template>

<style scoped lang="scss">
.qr {
  display: grid;
  justify-items: center;
  gap: .4em;
  min-height: 0;
  max-width: 100%;
}

@container module-frame (min-width: 14rem) and (min-aspect-ratio: 2 / 1) {
  .qr:has(.code) {
    grid-template-columns: auto minmax(0, 1fr);
    align-items: center;
    gap: var(--space-3);
  }
}

.code {
  display: block;
  width: var(--qr-size, min(100%, 9rem));
  aspect-ratio: 1;

  svg {
    display: block;
    width: 100%;
    height: 100%;
  }

  rect {
    fill: var(--page);
  }

  path {
    fill: var(--espresso);
  }
}

.caption {
  max-width: 100%;
  font-size: var(--module-caption);
  color: var(--module-label);
  overflow-wrap: anywhere;
  text-align: center;
}
</style>
