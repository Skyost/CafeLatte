<script setup lang="ts">
import { ChevronDown, type LucideIcon } from '@lucide/vue'

const props = defineProps<{ title: string, icon: LucideIcon, preference: string }>()
const id = useId()
const open = ref(false)
onMounted(() => {
  open.value = localStorage.getItem(props.preference) === 'true'
})
function toggle() {
  open.value = !open.value
  localStorage.setItem(props.preference, String(open.value))
}
</script>

<template>
  <section
    class="agenda-disclosure"
    :aria-labelledby="id + '-title'"
  >
    <h3>
      <button
        type="button"
        class="disclosure-toggle"
        :aria-expanded="open"
        :aria-controls="id + '-body'"
        :aria-describedby="id + '-label ' + id + '-summary'"
        @click="toggle"
      >
        <component
          :is="icon"
          :size="19"
          aria-hidden="true"
        />
        <span :id="id + '-title'">{{ title }}</span>
        <ChevronDown
          class="chevron"
          :size="16"
          aria-hidden="true"
        />
      </button>
    </h3>
    <div class="disclosure-preview">
      <div
        :id="id + '-label'"
        class="preview-label"
      >
        <slot
          name="label"
          :open="open"
        />
      </div>
      <div
        v-if="open && $slots.action"
        class="preview-action"
      >
        <slot name="action" />
      </div>
      <div
        :id="id + '-summary'"
        class="preview-detail"
      >
        <slot name="summary" />
      </div>
    </div>
    <div
      v-show="open"
      :id="id + '-body'"
      class="disclosure-body"
    >
      <slot />
    </div>
  </section>
</template>

<style scoped lang="scss">
.agenda-disclosure {
  --agenda-label: 600 .9375rem / 1.4 var(--sans);
  --agenda-copy: 400 .9rem / 1.45 var(--sans);
  --agenda-meta: 400 .83rem / 1.4 var(--sans);

  padding: var(--space-3) var(--card-inset) var(--space-4);
  overflow-wrap: anywhere;
  color: var(--ink);

  & + & {
    border-block-start: 1px solid var(--line);
  }
}

.disclosure-toggle {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr) auto;
  align-items: center;
  gap: var(--space-2);
  min-height: 2.5rem;
  width: calc(100% + .5rem);
  margin-inline: calc(-1 * var(--space-1));
  border-radius: var(--radius-sm);
  padding: .15rem var(--space-1);
  color: var(--espresso);
  text-align: start;
  font: 400 clamp(1.15rem, 7.5cqw, var(--card-title)) / 1.12 var(--serif);
  letter-spacing: -.025em;

  svg {
    color: var(--roast);
  }

  &:hover {
    color: var(--roast);
    background: var(--panel-tint);
  }

  .chevron {
    box-sizing: content-box;
    padding: var(--space-1);
  }

  &[aria-expanded='true'] .chevron {
    transform: rotate(180deg);
  }
}

.disclosure-preview {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  align-items: center;
  gap: .15rem var(--space-1);
  margin-block-start: var(--space-1);
}

.preview-label,
.disclosure-body :deep(h4),
.disclosure-body :deep(summary) {
  color: var(--ink);
  font: var(--agenda-label);
}

.preview-action {
  display: flex;
  margin-block: calc(-1 * var(--space-1));
}

.preview-detail {
  grid-column: 1 / -1;
  color: var(--muted);
  font: var(--agenda-meta);
}

.disclosure-body {
  margin-block-start: var(--space-3);
  font: var(--agenda-copy);

  :deep(h4) {
    margin: 0 0 var(--space-1);
  }
}
</style>
