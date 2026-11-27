<script setup lang="ts">
import { publicHolidayTerritories } from '#shared/public-holidays'

const { zone, zones, selection, automaticTerritory, status: schoolStatus, publicStatus } = useAgendaHolidays()
</script>

<template>
  <label>Vacances scolaires
    <select v-model="zone">
      <option value="">Ne pas afficher</option>
      <option
        v-for="name in zones"
        :key="name"
        :value="name"
      >{{ name }}</option>
    </select>
  </label>
  <label>Jours fériés
    <select v-model="selection">
      <option value="auto">Automatique · {{ publicHolidayTerritories[automaticTerritory] }}</option>
      <option
        v-for="(name, key) in publicHolidayTerritories"
        :key="key"
        :value="key"
      >{{ name }}</option>
      <option value="off">Ne pas afficher</option>
    </select>
  </label>
  <p
    v-if="schoolStatus === 'error' || publicStatus === 'error'"
    role="status"
    class="hint"
  >
    {{ schoolStatus === 'error' ? 'Le calendrier des vacances scolaires est indisponible.' : '' }}
    {{ publicStatus === 'error' ? 'Le calendrier des jours fériés est indisponible.' : '' }}
  </p>
</template>
