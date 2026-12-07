<script setup lang="ts">
const props = defineProps<{
  /** Last stored completion state. Shown again once the pending save settles. */
  done: boolean
  /** Temporarily prevent changes, including while another operation updates this item. */
  busy?: boolean
  /** Accessible name when the calling view does not supply a wrapping label. */
  label?: string
  /** Persist the requested state. The triggering input is available for focus management. */
  save: (done: boolean, input: HTMLInputElement) => Promise<void>
}>()
const pending = ref<boolean>()
const locked = computed(() => props.busy || pending.value !== undefined)

/** Keep keyboard focus while saving, and restore the stored value if the write fails. */
async function change(event: Event) {
  const input = event.target as HTMLInputElement
  pending.value = input.checked
  try {
    await props.save(input.checked, input)
  }
  finally {
    pending.value = undefined
  }
}
</script>

<template>
  <Checkbox
    binary
    :model-value="pending ?? done"
    :aria-label="label"
    :pt="{ input: { 'aria-disabled': locked } }"
    @click.capture="locked && $event.preventDefault()"
    @change="change"
  />
</template>
