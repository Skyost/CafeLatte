<script setup lang="ts">
import type Quill from 'quill'
import 'quill/dist/quill.snow.css'
import { documentText, type TextOp } from '#shared/lesson-document'

const props = withDefaults(defineProps<{ initial: TextOp[], revision?: number, readOnly?: boolean, label?: string }>(), { label: 'Contenu de la séance' })
const emit = defineEmits<{ change: [string, TextOp[]] }>()
const host = ref<HTMLElement>(),
  bar = ref<HTMLElement>()
let editor: Quill | undefined
let refreshDocument: (() => void) | undefined
onMounted(async () => {
  const { default: Quill, Delta } = await import('quill')
  if (!host.value) {
    return
  }
  editor = new Quill(host.value, {
    theme: 'snow',
    readOnly: props.readOnly,
    formats: ['bold', 'italic', 'underline', 'strike', 'script', 'list', 'header'],
    modules: {
      toolbar: bar.value || false
    }
  })
  for (const button of bar.value?.querySelectorAll('button[title]') ?? []) {
    button.setAttribute('aria-label', button.getAttribute('title')!)
  }
  editor.setContents(new Delta(props.initial), 'silent')
  refreshDocument = () => {
    const change = editor!.getContents().diff(new Delta(props.initial))
    if (change.length()) {
      editor!.updateContents(change, 'silent')
    }
    editor!.history.clear()
  }
  editor.root.setAttribute('role', 'textbox')
  editor.root.setAttribute('aria-label', props.label)
  editor.root.setAttribute('aria-readonly', String(Boolean(props.readOnly)))
  editor.root.setAttribute('aria-multiline', 'true')
  editor.on('text-change', () => {
    const ops = editor!.getContents().ops as TextOp[]
    emit('change', documentText(ops), ops)
  })
})
watch(() => props.revision, () => refreshDocument?.())
watch(() => props.label, label => editor?.root.setAttribute('aria-label', label))
onBeforeUnmount(() => {
  editor?.off('text-change')
})
</script>

<template>
  <div class="lesson-prose">
    <div class="field-label prose-label">
      {{ label }}
    </div>
    <div
      v-if="!readOnly"
      ref="bar"
      aria-label="Mise en forme"
    >
      <button
        type="button"
        class="ql-bold"
        aria-label="Gras"
        title="Gras"
      />
      <button
        type="button"
        class="ql-italic"
        aria-label="Italique"
        title="Italique"
      />
      <button
        type="button"
        class="ql-underline"
        aria-label="Souligné"
        title="Souligné"
      />
      <button
        type="button"
        class="ql-strike"
        aria-label="Barré"
        title="Barré"
      />
      <button
        type="button"
        class="ql-script"
        value="super"
        aria-label="Exposant"
        title="Exposant"
      />
      <button
        type="button"
        class="ql-script"
        value="sub"
        aria-label="Indice"
        title="Indice"
      />
      <button
        type="button"
        class="ql-header"
        value="2"
        aria-label="Intertitre"
        title="Intertitre"
      />
      <button
        type="button"
        class="ql-list"
        value="bullet"
        aria-label="Liste à puces"
        title="Liste à puces"
      />
      <button
        type="button"
        class="ql-list"
        value="ordered"
        aria-label="Liste numérotée"
        title="Liste numérotée"
      />
    </div>
    <div ref="host" />
  </div>
</template>

<style scoped lang="scss">
.prose-label {
  margin-block-end: var(--space-2);
}

.lesson-prose {
  :deep(.ql-toolbar) {
    background: var(--paper);
    border-color: var(--control-border);
    border-radius: var(--radius-md) var(--radius-md) 0 0;
    color: var(--roast);
  }

  // Snow sets stroke and fill directly on the SVG when a tool is active or focused.
  :deep(.ql-toolbar.ql-snow button :is(.ql-stroke, .ql-stroke-miter)) {
    stroke: currentcolor;
  }

  :deep(.ql-toolbar.ql-snow button .ql-fill),
  :deep(.ql-toolbar.ql-snow button .ql-stroke.ql-fill) {
    fill: currentcolor;
  }

  :deep(.ql-toolbar button:is(:hover, :focus)) {
    color: var(--espresso);
  }

  :deep(.ql-toolbar button.ql-active) {
    color: var(--crema);
  }

  :deep(.ql-editor.ql-blank::before) {
    color: var(--muted);
  }

  :deep(.ql-container) {
    height: auto;
    font: inherit;
    background: var(--page);
    border-color: var(--control-border);
    border-radius: 0 0 var(--radius-md) var(--radius-md);
  }

  :deep(.ql-editor) {
    height: auto;
    min-height: 7rem;
    max-height: 45vh;
    overflow-y: auto;
  }

  :deep(.ql-toolbar button) {
    min-height: 28px;
    width: 34px;
  }

  :deep(:focus-visible) {
    outline: var(--focus-ring);
  }
}
</style>
