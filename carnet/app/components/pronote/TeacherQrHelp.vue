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
  if (ent.value) {
    return props.portals?.find(portal => portal.id === ent.value)?.url
  }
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
      <LatteSelect
        v-if="portals?.length"
        v-model="ent"
        label="Portail de l’établissement"
        searchable
        :options="[{ label: 'Espace Professeurs PRONOTE', value: '' }, ...portals.map(provider => ({ label: provider.name, value: provider.id }))]"
      />
      <label v-if="!ent && !linked">Code UAI ou adresse du portail PRONOTE
        <InputText
          v-model="address"
          type="text"
          autocapitalize="none"
          spellcheck="false"
          placeholder="0000001A"
        />
      </label>
      <Button
        v-if="target"
        :href="target"
        as="a"
        variant="outlined"
        target="_blank"
        rel="noopener noreferrer"
      >
        {{ ent ? 'Ouvrir mon ENT' : 'Ouvrir mon portail professeur' }}
        <ExternalLink
          :size="16"
          aria-hidden="true"
        />
      </Button>
    </div>
  </details>
</template>

<style scoped lang="scss">
.qr-help {
  max-width: 36rem;
  border-top: 1px solid var(--line);

  summary {
    width: fit-content;
    padding-block: var(--space-3);
    font-weight: var(--weight-semibold);
    cursor: pointer;
  }

  div, label {
    display: grid;
    gap: var(--space-2);
  }

  div {
    gap: var(--space-4);
  }

  ol {
    display: grid;
    gap: var(--space-1);
    margin: 0;
    padding-inline-start: var(--space-6);
  }

  a {
    justify-self: start;
  }
}
</style>
