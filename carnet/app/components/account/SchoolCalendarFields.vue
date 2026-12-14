<script setup lang="ts">
import { publicHolidayTerritories } from '#shared/public-holidays'

// Visiting the account page alone should not fetch either calendar.
const checkDates = ref(false)
const { zone, zones, selection, automaticTerritory, status: schoolStatus, publicStatus } = useAgendaHolidays(checkDates)
</script>

<template>
  <div
    class="calendar-fields"
    @focusin="checkDates = true"
  >
    <LatteSelect
      v-model="zone"
      label="Vacances scolaires"
      :options="[{ label: 'Ne pas afficher', value: '' }, ...zones.map(name => ({ label: name, value: name }))]"
    />
    <LatteSelect
      v-model="selection"
      label="Jours fériés"
      :options="[
        { label: publicHolidayTerritories[automaticTerritory] + ' (auto)', value: 'auto' },
        ...Object.entries(publicHolidayTerritories).map(([value, label]) => ({ label, value })),
        { label: 'Ne pas afficher', value: 'off' },
      ]"
    />
  </div>
  <p
    v-if="schoolStatus === 'error' || publicStatus === 'error'"
    role="status"
    class="hint"
  >
    {{ schoolStatus === 'error' ? 'Le calendrier des vacances scolaires est indisponible.' : '' }}
    {{ publicStatus === 'error' ? 'Le calendrier des jours fériés est indisponible.' : '' }}
  </p>
</template>

<style scoped lang="scss">
.calendar-fields {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 12rem), 1fr));
  gap: var(--space-3);

  .select-field {
    grid-template-rows: auto 1fr;
    gap: var(--space-1);
  }

  :deep(.field-label) {
    color: var(--muted);
    font-weight: var(--weight-medium);
  }

  :deep(.latte-select) {
    background: var(--foam);
    border-color: var(--line);
    font-weight: var(--weight-medium);
  }

  :deep([role='combobox']) {
    padding-block: var(--space-2);
    white-space: normal;
  }
}
</style>
