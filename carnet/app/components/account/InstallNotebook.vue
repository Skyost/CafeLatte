<script setup lang="ts">
import { Download, Smartphone } from '@lucide/vue'

const { prompt, installed, install } = useNuxtApp().$installation
const failed = ref(false)
async function requestInstallation() {
  failed.value = false
  try {
    await install()
  }
  catch {
    failed.value = true
  }
}
</script>

<template>
  <section
    v-if="!installed"
    class="account-card"
  >
    <AccountActionRow>
      <h2><Smartphone :size="20" />Installer le carnet</h2>
      <p v-if="prompt">
        Accédez directement à Café Latte depuis cet appareil.
      </p>
      <p v-else>
        Sur iPhone ou iPad, ouvrez le carnet dans Safari, touchez « Partager », puis « Sur l’écran d’accueil ».
        Sur Android, choisissez « Ajouter à l’écran d’accueil » dans le menu du navigateur.
      </p>
      <p>Seul le carnet local fonctionne hors ligne. Le carnet synchronisé nécessite une connexion.</p>
      <template
        v-if="prompt"
        #actions
      >
        <Button
          variant="outlined"
          @click="requestInstallation"
        >
          <Download :size="16" />Installer Café Latte
        </Button>
      </template>
    </AccountActionRow>
    <LatteMessage
      v-if="failed"
      severity="error"
    >
      Installation interrompue. Réessayez depuis le menu de votre navigateur.
    </LatteMessage>
  </section>
</template>
