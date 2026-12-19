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
      <Button
        type="button"
        variant="text"
        aria-label="Fermer"
        @click="emit('update:visible', false)"
      >
        <template #icon>
          <X :size="20" />
        </template>
      </Button>
    </template>
    <slot />
  </Dialog>
</template>

<!-- OpenVue renders these elements in its portal. Pass the local classes through its part API. -->
<style module lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.mask {
  position: fixed;
  inset: 0;
  z-index: 1000;
  display: flex;
  align-items: center;
  justify-content: center;
  background: color-mix(in srgb, var(--shadow) 70%, transparent);
  padding: var(--space-5);
}

.panel {
  background: var(--page);
  border-radius: var(--radius-lg);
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
  gap: var(--space-4);
  padding: var(--space-4) var(--space-6);
  border-bottom: 1px solid var(--line);

  h2 {
    font-size: var(--text-2xl);
  }
}

.body {
  display: grid;
  align-content: start;
  gap: var(--space-4);
  overflow: auto;
  overscroll-behavior: contain;
  padding: var(--space-5) var(--space-6);

  > :is(:global(.button), :global(.text-button)) {
    justify-self: start;
  }
}

.wide {
  width: min(920px, 100%);

  .body {
    padding: clamp(14px, 3vw, var(--space-8));
  }

  h3:not(:global(.form-section)) {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    font-size: var(--text-body);
  }
}

@media (width <= #{$compact}) {
  .mask {
    padding: var(--space-2);
  }

  .panel {
    max-height: 95dvh;
  }

  .head {
    padding: var(--space-3) var(--space-4);
  }

  .body {
    padding: var(--space-4);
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
