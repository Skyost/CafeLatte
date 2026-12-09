<script setup lang="ts">
import { publicHolidayTerritories } from '#shared/public-holidays'

const { zone, zones, selection, automaticTerritory, status: schoolStatus, publicStatus } = useAgendaHolidays()
</script>

<template>
  <LatteSelect
    v-model="zone"
    label="Vacances scolaires"
    :options="[{ label: 'Ne pas afficher', value: '' }, ...zones.map(name => ({ label: name, value: name }))]"
  />
  <LatteSelect
    v-model="selection"
    label="Jours fériés"
    :options="[
      { label: 'Automatique · ' + publicHolidayTerritories[automaticTerritory], value: 'auto' },
      ...Object.entries(publicHolidayTerritories).map(([value, label]) => ({ label, value })),
      { label: 'Ne pas afficher', value: 'off' },
    ]"
  />
  <p
    v-if="schoolStatus === 'error' || publicStatus === 'error'"
    role="status"
    class="hint"
  >
    {{ schoolStatus === 'error' ? 'Le calendrier des vacances scolaires est indisponible.' : '' }}
    {{ publicStatus === 'error' ? 'Le calendrier des jours fériés est indisponible.' : '' }}
  </p>
</template>
