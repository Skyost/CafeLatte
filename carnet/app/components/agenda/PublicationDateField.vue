<script setup lang="ts">
import { Eye } from '@lucide/vue'
import { dateKey, journalVisibility } from '~/utils/planner'

/** One form value, either a visibility mode or an explicit local calendar day. */
const choice = defineModel<string>({ required: true })
const props = defineProps<{
  /** Visibility date last read in PRONOTE. */
  observed?: string
  /** Lesson day, offered as the first deferred date. */
  lessonDay?: string
  disabled?: boolean
}>()
const hintId = useId()
const options = [
  { label: 'Par défaut dans PRONOTE', value: 'automatic' },
  { label: 'Dès l’envoi', value: 'immediate' },
  { label: 'À partir du…', value: 'scheduled' }
]
const mode = computed({
  get: () => ['immediate', 'automatic'].includes(choice.value) ? choice.value : 'scheduled',
  set: (value: string) => {
    const today = dateKey(new Date())
    choice.value = value === 'scheduled' ? props.lessonDay && props.lessonDay > today ? props.lessonDay : today : value
  }
})
const current = computed(() => journalVisibility(props.observed))
</script>

<template>
  <div class="publication-date">
    <div class="choice">
      <LatteSelect
        v-model="mode"
        label="Visibilité dans PRONOTE"
        :options="options"
        :disabled="disabled"
        :describedby="hintId"
      >
        <template #label>
          <Eye
            :size="17"
            aria-hidden="true"
          />Visibilité dans PRONOTE
        </template>
      </LatteSelect>
      <label v-if="mode === 'scheduled'">Visible à partir du
        <InputText
          v-model="choice"
          type="date"
          required
          :disabled="disabled"
        />
      </label>
    </div>
    <small :id="hintId">
      <template v-if="mode === 'automatic'">
        PRONOTE applique votre réglage de début ou de fin de cours.
      </template>
      <template v-else-if="mode === 'immediate'">
        Le contenu et le travail à faire seront visibles dès l’envoi.
      </template>
      <template v-else>
        Le contenu et le travail à faire seront visibles à cette date.
      </template>
      <template v-if="current">
        Actuellement : {{ current.charAt(0).toLowerCase() + current.slice(1) }}.
      </template>
    </small>
  </div>
</template>

<style scoped lang="scss">
.publication-date {
  display: grid;
  gap: var(--space-2);
  min-width: 0;
  padding-top: var(--space-4);
  border-top: 1px solid var(--line);

  small {
    color: var(--muted);
  }
}

.choice {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 16rem), 1fr));
  align-items: end;
  gap: var(--space-3);

  svg {
    vertical-align: middle;
    margin-right: var(--space-2);
  }
}
</style>
