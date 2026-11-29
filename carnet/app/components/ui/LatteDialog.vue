<script setup lang="ts">
import Dialog from 'openvue/dialog'
import { X } from '@lucide/vue'

defineProps<{ visible: boolean, title: string, wide?: boolean }>()
const labelId = useId()
const emit = defineEmits<{ 'update:visible': [boolean] }>()
</script>

<template>
  <Dialog
    :visible="visible"
    modal
    :draggable="false"
    :closable="false"
    :header="title"
    :block-scroll="true"
    :pt="{
      mask: {
        class: $style.mask,
      },
      root: {
        'class': [$style.panel, wide && $style.wide],
        'aria-labelledby': labelId,
      },
      headerActions: {
        style: 'display:none',
      },
      header: {
        class: $style.head,
      },
      content: {
        class: $style.body,
      },
    }"
    @update:visible="emit('update:visible', $event)"
  >
    <template #header>
      <h2 :id="labelId">
        {{ title }}
      </h2>
      <button
        type="button"
        class="icon-button"
        aria-label="Fermer"
        @click="emit('update:visible', false)"
      >
        <X :size="20" />
      </button>
    </template>
    <slot />
  </Dialog>
</template>

<!-- OpenVue renders these elements in its portal. Pass the local classes through its part API. -->
<style module lang="scss">
.mask {
  position: fixed;
  inset: 0;
  z-index: 1000;
  display: flex;
  align-items: center;
  justify-content: center;
  background: color-mix(in srgb, var(--shadow) 70%, transparent);
  padding: 18px;
}

.panel {
  background: var(--page);
  border-radius: 14px;
  border: 1px solid var(--line);
  width: min(575px, 100%);
  max-height: min(91svh, 920px);
  display: flex;
  flex-direction: column;
  box-shadow: 0 22px 80px color-mix(in srgb, var(--shadow) 30%, transparent);
}

.head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 17px 22px;
  border-bottom: 1px solid var(--line);

  h2 {
    font-size: 1.8rem;
  }
}

.body {
  display: grid;
  align-content: start;
  gap: .85rem;
  overflow: auto;
  overscroll-behavior: contain;
  padding: 21px 22px;

  > :is(:global(.button), :global(.text-button)) {
    justify-self: start;
  }

  :global(.alert) > :global(.reconnect) {
    margin-block-start: .65rem;
  }
}

.wide {
  width: min(920px, 100%);

  .body {
    padding: clamp(14px, 3vw, 32px);
  }

  h3 {
    display: flex;
    align-items: center;
    gap: .5rem;
    font-size: 1rem;
  }
}

@media (width <= 720px) {
  .mask {
    padding: 8px;
  }

  .panel {
    max-height: 95dvh;
  }

  .head {
    padding: 12px 16px;
  }

  .body {
    padding: 16px;
  }
}

@media (prefers-reduced-motion: no-preference) {
  .panel {
    animation: open-dialog 0.15s ease-out;
  }

  @keyframes open-dialog {
    from {
      transform: translateY(5px);
      opacity: 0.5;
    }

    to {
      transform: translateY(0);
      opacity: 1;
    }
  }
}
</style>
