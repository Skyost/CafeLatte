<script setup lang="ts">
import { ExternalLink } from '@lucide/vue'
import type { EntPortal } from '#shared/ent-portals'
import { teacherPortal } from '#shared/pronote-portal'

const props = defineProps<{
  school: string
  linked: boolean
  portals?: EntPortal[]
}>()

const address = ref(props.school)
const ent = ref('')
const target = computed(() => {
  if (ent.value) return props.portals?.find(portal => portal.id === ent.value)?.url
  try {
    return teacherPortal(address.value).href
  }
  catch {
    return undefined
  }
})
</script>

<template>
  <details class="qr-help">
    <summary>Où trouver mon QR code ?</summary>
    <div>
      <ol>
        <li>Ouvrez votre Espace Professeurs PRONOTE, en passant par votre ENT si nécessaire.</li>
        <li>À côté de votre nom, ouvrez le QR d’ajout de compte mobile et choisissez un code à quatre chiffres.</li>
        <li>Revenez dans Café Latte, scannez le QR ou importez son image, puis saisissez ce code.</li>
      </ol>
      <label v-if="portals?.length">Portail de l’établissement
        <select v-model="ent">
          <option value="">Espace Professeurs PRONOTE</option>
          <option
            v-for="provider in portals"
            :key="provider.id"
            :value="provider.id"
          >{{ provider.name }}</option>
        </select>
      </label>
      <label v-if="!ent && !linked">Code UAI ou adresse du portail PRONOTE
        <input
          v-model="address"
          type="text"
          autocapitalize="none"
          spellcheck="false"
          placeholder="0000001A"
        >
      </label>
      <a
        v-if="target"
        :href="target"
        class="button"
        target="_blank"
        rel="noopener noreferrer"
      >
        {{ ent ? 'Ouvrir mon ENT' : 'Ouvrir mon portail professeur' }}
        <ExternalLink
          :size="16"
          aria-hidden="true"
        />
      </a>
    </div>
  </details>
</template>

<style scoped lang="scss">
.qr-help {
  max-width: 36rem;
  border-top: 1px solid var(--line);

  summary {
    width: fit-content;
    padding-block: 0.75rem;
    font-weight: 600;
    cursor: pointer;
  }

  div, label {
    display: grid;
    gap: 0.45rem;
  }

  div {
    gap: 0.9rem;
  }

  ol {
    display: grid;
    gap: 0.35rem;
    margin: 0;
    padding-inline-start: 1.5rem;
  }

  a {
    justify-self: start;
  }
}
</style>
