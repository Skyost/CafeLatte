<script setup lang="ts">
import { palette } from '@cafe-latte/shared/palette'
import { Check, Highlighter, Palette, RemoveFormatting, Type } from '@lucide/vue'
import Popover from 'openvue/popover'
import type { LessonPaint } from '~/utils/lesson-editor'

const props = defineProps<{ paint: LessonPaint, value?: string }>()
const emit = defineEmits<{ choose: [shade?: string] }>()
const panel = useTemplateRef('panel')
const id = useId()
const expanded = ref(false)
const ink = computed(() => props.paint === 'color')
const label = computed(() => ink.value ? 'Couleur du texte' : 'Surlignage')
// Each ink has a lighter counterpart for highlighting on the same document.
const blue = '#235cad'
const yellow = '#ffe985'
const sample = computed(() => props.value || (ink.value ? blue : yellow))
const shades = [
  ['Brun', '#79472c', '#f1d8bc'],
  ['Rouge', '#b33435', '#ffc7c3'],
  ['Orange', '#b14d13', '#ffd49e'],
  ['Jaune', '#876007', yellow],
  ['Vert', '#327044', '#c2ebbd'],
  ['Sarcelle', '#116865', '#abe8e2'],
  ['Bleu', blue, '#bddcff'],
  ['Violet', '#7145a1', '#ddccff'],
  ['Rose', '#a3326b', '#ffc6e0'],
  ['Gris', '#505967', '#dce1ea']
] as const
const colors = computed(() => shades.map(([name, text, fill]) => ({ name, shade: ink.value ? text : fill })))

function choose(shade?: string) {
  panel.value?.hide()
  emit('choose', shade)
}
</script>

<template>
  <Button
    type="button"
    variant="text"
    class="paint-tool"
    :style="{ '--sample': sample }"
    :title="label"
    :aria-label="label"
    :aria-expanded="expanded"
    :aria-controls="id"
    aria-haspopup="dialog"
    @mousedown.prevent
    @click="panel?.toggle($event)"
  >
    <template #icon>
      <component
        :is="ink ? Type : Highlighter"
        :size="16"
        aria-hidden="true"
      />
    </template>
  </Button>
  <Popover
    :id="id"
    ref="panel"
    :aria-label="label"
    @show="expanded = true"
    @hide="expanded = false"
  >
    <div class="palette">
      <strong>{{ label }}</strong>
      <div class="swatches">
        <Button
          v-for="({ name, shade }, index) in colors"
          :key="shade"
          type="button"
          variant="text"
          class="swatch"
          :style="{ '--sample': shade }"
          :aria-label="name"
          :title="name"
          :aria-pressed="value === shade"
          :autofocus="index === 0"
          @click="choose(shade)"
        >
          <template #icon>
            <Check
              v-if="value === shade"
              :size="16"
              :color="ink ? 'white' : palette.light.espresso"
              aria-hidden="true"
            />
          </template>
        </Button>
      </div>
      <label class="custom">
        <Palette :size="16" />Personnaliser
        <input
          type="color"
          :value="sample"
          @change="choose(($event.target as HTMLInputElement).value)"
        >
      </label>
      <Button
        type="button"
        variant="link"
        @click="choose()"
      >
        <RemoveFormatting :size="16" />
        {{ ink ? 'Couleur par défaut' : 'Sans surlignage' }}
      </Button>
    </div>
  </Popover>
</template>

<style scoped lang="scss">
.paint-tool {
  position: relative;
  padding-bottom: var(--space-1);

  &::after {
    content: '';
    position: absolute;
    bottom: var(--space-1);
    width: 1.1rem;
    height: 3px;
    background: var(--sample);
    border-radius: var(--radius-pill);
  }
}

.palette {
  display: grid;
  padding: var(--space-3);
  gap: var(--space-1);
  border: 1px solid var(--control-border);
  border-radius: var(--radius-lg);
  background: var(--page);
  color: var(--espresso);
  font-size: var(--text-md);
  box-shadow: 0 6px 20px color-mix(in srgb, var(--shadow) 17%, transparent);

  .custom, .text-button {
    position: relative;
    display: flex;
    align-items: center;
    justify-content: flex-start;
    gap: var(--space-2);
    width: 100%;
    padding: var(--space-2);
    border-radius: var(--radius-sm);
    font-size: inherit;
    color: var(--roast-dark);
    cursor: pointer;

    &:hover {
      background: var(--foam);
      text-decoration: none;
    }
  }

  .custom:focus-within {
    outline: var(--focus-ring);
  }

  input {
    position: absolute;
    inset: 0;
    width: 100%;
    height: 100%;
    opacity: 0;
    cursor: pointer;
  }
}

.swatches {
  display: grid;
  grid-template-columns: repeat(5, var(--space-8));
  gap: var(--space-1);
  margin-block: var(--space-2) var(--space-1);
  padding-block-end: var(--space-3);
  border-bottom: 1px solid var(--line);

  .swatch {
    width: var(--space-8);
    height: var(--space-8);
    background: var(--sample);
    border-radius: var(--radius-sm);
    box-shadow: inset 0 0 0 1px color-mix(in srgb, var(--shadow) 10%, transparent);

    &:hover, &[aria-pressed='true'] {
      outline: 1px solid var(--espresso);
      outline-offset: 1px;
    }
  }
}
</style>
