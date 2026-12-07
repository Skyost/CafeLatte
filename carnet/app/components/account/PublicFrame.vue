<script setup lang="ts">
import { CodeXml } from '@lucide/vue'

const { siteOrigin } = useAppConfig()
const about = ref(false)
</script>

<template>
  <PublicShell
    :site-root="siteOrigin ? siteOrigin + '/' : null"
    @about="about = true"
  >
    <slot />
    <LatteDialog
      v-if="!siteOrigin"
      v-model:visible="about"
      title="À propos de Café Latte"
    >
      <p
        autofocus
        tabindex="-1"
      >
        Café Latte est un carnet libre pour les enseignants. Il réunit l’agenda, le cahier de textes et les outils de classe.
      </p>
      <p>Ce serveur Café Latte peut être géré par un établissement ou par un enseignant. Le logiciel est disponible sous licence MIT.</p>
      <Button
        as="a"
        variant="link"
        :href="sourceCode.url"
        target="_blank"
        rel="noopener"
      >
        <CodeXml :size="16" />Voir le code sur La Forge
      </Button>
    </LatteDialog>
  </PublicShell>
</template>
