<script setup lang="ts">
import { ChevronDown, type LucideIcon } from '@lucide/vue'

const props = defineProps<{
  title: string
  icon: LucideIcon
  /** Only lesson panels with a key remember explicit toggles across entries. */
  preference?: 'preparation' | 'previous' | 'homework' | 'calendar' | 'visibility'
  /** Open this instance, e.g. when adding homework from the agenda. */
  expanded?: boolean
  /** Keep the heading static when the same fields are used outside a lesson. */
  fixed?: boolean
  count?: number
}>()
const id = useId()
const key = props.preference && 'cafe-latte.agenda.lesson.' + props.preference
const open = ref(!!(props.fixed || props.expanded))
if (!open.value && key && import.meta.client) {
  try {
    open.value = localStorage.getItem(key) === 'true'
  }
  catch { /* Leave optional panels closed when storage is unavailable. */ }
}

function toggle() {
  open.value = !open.value
  if (key) {
    try {
      localStorage.setItem(key, String(open.value))
    }
    catch { /* The current form still works without a saved preference. */ }
  }
}

/** Reveal an action result or an invalid field without changing the saved preference. */
function reveal() {
  open.value = true
}
defineExpose({ reveal })
</script>

<template>
  <section
    class="entry-section"
    :class="{ collapsed: !open }"
    :aria-labelledby="id + '-title'"
  >
    <h3
      v-if="fixed"
      :id="id + '-title'"
      class="form-section"
    >
      <component
        :is="icon"
        :size="18"
        aria-hidden="true"
      />{{ title }}
    </h3>
    <div
      v-else
      class="section-header"
    >
      <h3 class="form-section">
        <button
          type="button"
          :aria-controls="id"
          :aria-expanded="open"
          @click="toggle"
        >
          <component
            :is="icon"
            :size="18"
            aria-hidden="true"
          />
          <span :id="id + '-title'">{{ title }}</span>
          <small v-if="count">{{ count }}</small>
          <ChevronDown
            class="chevron"
            :size="16"
            aria-hidden="true"
          />
        </button>
      </h3>
      <slot
        v-if="open"
        name="actions"
      />
    </div>
    <!-- Keep editors, pending attachments and inputs alive while collapsed. -->
    <div
      v-show="open"
      :id="id"
      class="section-fields"
      @invalid.capture="reveal"
    >
      <slot />
    </div>
  </section>
</template>

<style scoped lang="scss">
.entry-section {
  min-width: 0;
  border-block-start: 1px solid var(--line);

  // Match the space above and below the toggle within the form's vertical rhythm.
  &.collapsed {
    margin-block-end: calc(-1 * var(--space-3));
  }

  > h3 {
    padding-block-start: var(--space-4);
  }
}

.section-header {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-1) var(--space-4);
  padding-block-start: var(--space-2);

  h3 {
    flex: 1 0 auto;
    max-width: 100%;
  }

  button {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    width: 100%;
    min-height: 2.75rem;
    padding: 0;
    font: inherit;
    text-align: start;
    color: inherit;
    border-radius: var(--radius-sm);

    @media (hover: hover) {
      &:hover {
        color: var(--roast);
      }
    }

    &[aria-expanded='true'] .chevron {
      transform: rotate(180deg);
    }
  }

  small {
    color: var(--muted);
    font: var(--weight-semibold) var(--text-sm) var(--sans);
    padding: var(--space-1) var(--space-2);
    background: var(--panel-tint);
    border-radius: var(--radius-sm);
  }

  .chevron {
    color: var(--muted);
  }
}

.section-fields {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: var(--space-3);
  margin-block-start: var(--space-3);
}
</style>
