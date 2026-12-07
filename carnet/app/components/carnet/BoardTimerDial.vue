<script setup lang="ts">
import { Minus, Plus } from '@lucide/vue'

const props = defineProps<{ time: string }>()
const emit = defineEmits<{ adjust: [seconds: number] }>()
const units = [
  { name: 'heure', seconds: 3600 },
  { name: 'minute', seconds: 60 },
  { name: 'seconde', seconds: 1 }
]
// The timer gains an hour group at 60 minutes. The minute and second columns keep their keys and focus.
const groups = computed(() => {
  const parts = props.time.split(':')
  return parts.map((part, index) => {
    const unit = units[units.length - parts.length + index]!
    const value = unit.seconds === 3600 ? part : part.padStart(2, '0')
    return {
      unit: unit.name,
      digits: Array.from(value, (digit, place) => {
        const amount = 10 ** (value.length - place - 1)
        return { digit, step: amount * unit.seconds, label: amount + ' ' + unit.name + (amount > 1 ? 's' : '') }
      })
    }
  })
})
</script>

<template>
  <div
    class="timer-dial"
    :style="{ '--dial-fit': groups.length > 2 ? '16cqw' : '24cqw' }"
  >
    <span
      role="timer"
      aria-label="Temps restant"
      class="sr-only"
    >{{ time }}</span>
    <template
      v-for="(group, index) in groups"
      :key="group.unit"
    >
      <span
        v-if="index"
        class="separator"
        aria-hidden="true"
      >:</span>
      <div
        v-for="place in group.digits"
        :key="place.step"
        class="digit"
      >
        <Button
          type="button"
          variant="text"
          :aria-label="'Ajouter ' + place.label"
          :title="'Ajouter ' + place.label"
          @click="emit('adjust', place.step)"
        >
          <template #icon>
            <Plus
              :size="16"
              aria-hidden="true"
            />
          </template>
        </Button>
        <span aria-hidden="true">{{ place.digit }}</span>
        <Button
          type="button"
          variant="text"
          :aria-label="'Retirer ' + place.label"
          :title="'Retirer ' + place.label"
          :disabled="time === '0:00'"
          @click="emit('adjust', -place.step)"
        >
          <template #icon>
            <Minus
              :size="16"
              aria-hidden="true"
            />
          </template>
        </Button>
      </div>
    </template>
  </div>
</template>

<style scoped lang="scss">
.timer-dial {
  display: flex;
  align-items: center;
  justify-content: center;
  min-width: 0;
  max-width: 100%;
  font: 400 min(var(--module-display), var(--dial-fit)) / 1 var(--serif);
  font-variant-numeric: tabular-nums;
}

.digit {
  display: grid;
  justify-items: center;
  gap: .04em;
  min-width: 0;
  width: max(.62em, 24px);

  button {
    width: var(--dial-button, clamp(24px, 7cqw, 42px));
    height: var(--dial-button, clamp(24px, 7cqw, 42px));
    max-width: 100%;
    color: var(--module-label);

    svg {
      width: 55%;
      height: 55%;
    }
  }
}

.separator {
  padding-inline: .025em;
  color: var(--module-label);
}
</style>
