<script setup lang="ts">
import { Eye } from '@lucide/vue'
import { dateKey, journalVisibility } from '~/utils/planner'

/** Date from which students see the journal, as YYYY-MM-DD. Empty means as soon as it is sent. */
const date = defineModel<string>({ required: true })
const props = defineProps<{
  /** Visibility date last read in PRONOTE. */
  observed?: string
  /** Lesson day, offered as the first deferred date. */
  lessonDay?: string
  disabled?: boolean
}>()
const id = useId()
const options = [
  { label: 'Dès l’envoi', value: false },
  { label: 'À partir du…', value: true }
]
const deferred = computed({
  get: () => !!date.value,
  set: (value: boolean) => {
    // Offer the lesson day, or today for a lesson already past.
    const today = dateKey(new Date())
    date.value = value ? date.value || (props.lessonDay && props.lessonDay > today ? props.lessonDay : today) : ''
  }
})
const current = computed(() => journalVisibility(props.observed))
</script>

<template>
  <div
    class="publication-date"
    role="group"
    :aria-labelledby="id + '-title'"
  >
    <p
      :id="id + '-title'"
      class="title"
    >
      <Eye
        :size="17"
        aria-hidden="true"
      />Visibilité dans PRONOTE
    </p>
    <div class="choice">
      <SelectButton
        v-model="deferred"
        :options="options"
        option-label="label"
        option-value="value"
        :allow-empty="false"
        :disabled="disabled"
        aria-label="Moment où les élèves voient la séance"
      />
      <InputText
        v-if="deferred"
        v-model="date"
        type="date"
        required
        :disabled="disabled"
        aria-label="Visible à partir du"
      />
    </div>
    <small>
      {{ deferred
        ? 'Le contenu et le travail à faire apparaîtront aux élèves à cette date.'
        : 'Le contenu et le travail à faire apparaissent aux élèves dès leur envoi.' }}
      <template v-if="current">
        Actuellement : {{ current.charAt(0).toLowerCase() + current.slice(1) }}.
      </template>
    </small>
  </div>
</template>

<style scoped lang="scss">
.publication-date {
  display: grid;
  gap: var(--space-3);
  min-width: 0;
  padding-top: var(--space-4);
  border-top: 1px solid var(--line);

  .title {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    margin: 0;
    font-weight: var(--weight-semibold);
  }

  small {
    color: var(--muted);
  }
}

.choice {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-3);

  input {
    width: auto;
  }
}
</style>
