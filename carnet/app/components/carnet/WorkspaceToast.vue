<script setup lang="ts">
import { Check, CircleAlert, Info, LoaderCircle, X } from '@lucide/vue'

const { notice, dismiss } = useNotice()
const running = ref(false)
async function act() {
  const action = notice.value?.action
  if (!action || running.value) {
    return
  }
  running.value = true
  try {
    await action.run()
  }
  finally {
    running.value = false
  }
}
</script>

<template>
  <div
    v-if="notice"
    :role="notice.tone === 'error' ? 'alert' : 'status'"
    class="toast"
    :class="{ bad: notice.tone === 'error', progress: notice.tone === 'progress' }"
    :aria-busy="notice.tone === 'progress' ? 'true' : undefined"
  >
    <component
      :is="{ success: Check, info: Info, error: CircleAlert, progress: LoaderCircle }[notice.tone]"
      :size="16"
      aria-hidden="true"
    /><span>{{ notice.text }}</span>
    <template v-if="notice.action">
      <button
        class="toast-action"
        :disabled="running"
        @click="act"
      >
        {{ notice.action.label }}
      </button>
      <button
        class="toast-close"
        aria-label="Fermer le message"
        @click="dismiss"
      >
        <X :size="15" />
      </button>
    </template>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.toast {
  position: fixed;
  bottom: 23px;
  left: calc(50% + 117px);
  transform: translateX(-50%);
  background: var(--chrome);
  color: var(--on-chrome-strong);
  display: flex;
  gap: var(--space-2);
  align-items: center;
  max-width: min(90vw, 560px);
  width: max-content;
  border-radius: var(--radius-lg);
  padding: var(--space-3) var(--space-4);
  box-shadow: 0 8px 26px color-mix(in srgb, var(--shadow) 26%, transparent);
  z-index: 1100;
  font-size: var(--text-md);

  > svg {
    flex: none;
  }

  &.bad {
    background: var(--danger);
    color: var(--on-danger);
  }
}

.toast-action {
  margin-inline-start: var(--space-2);
  padding: var(--space-1) var(--space-3);
  border-radius: var(--radius-sm);
  color: var(--accent-light);
  font-weight: var(--weight-bold);

  &:hover {
    background: color-mix(in srgb, var(--on-chrome) 12%, transparent);
  }
}

.toast-close {
  display: grid;
  place-items: center;
  padding: var(--space-1);
  border-radius: var(--radius-xs);
  color: var(--on-chrome-muted);

  &:hover {
    color: var(--on-chrome-strong);
  }
}

@media (width <= #{$xl}) {
  .toast {
    left: calc(50% + 102px);
  }
}

@media (width <= #{$lg}) {
  .toast {
    left: calc(50% + 92px);
  }
}

@media (width <= #{$compact}) {
  .toast {
    left: 50%;
    bottom: 16px;
  }
}

@media (prefers-reduced-motion: no-preference) {
  .toast {
    animation: toast-in 0.18s ease-out;
  }

  .toast.progress > svg {
    animation: toast-turn 1s linear infinite;
  }

  @keyframes toast-turn {
    to {
      transform: rotate(1turn);
    }
  }

  @keyframes toast-in {
    from {
      opacity: 0;
      translate: 0 6px;
    }
  }
}
</style>
