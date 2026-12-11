<script setup lang="ts">
const { data: instance, error, refresh } = usePublicInstance()

/** Only the challenge proof crosses the WebView bridge. The app keeps the email and login code. */
function complete(token: string) {
  const bridge = (window as Window & { CafeLatteChallenge?: { postMessage: (value: string) => void } }).CafeLatteChallenge
  if (token) {
    bridge?.postMessage(token)
  }
}
</script>

<template>
  <main class="mobile-challenge">
    <h1>Vérification de la connexion</h1>
    <LoginChallenge
      v-if="instance?.turnstileSiteKey"
      :site-key="instance.turnstileSiteKey"
      @token="complete"
    />
    <LatteMessage
      v-else-if="error"
      severity="error"
    >
      Impossible de joindre le carnet.
      <Button
        variant="link"
        type="button"
        @click="refresh()"
      >
        Réessayer
      </Button>
    </LatteMessage>
    <p v-else-if="instance">
      La vérification est désactivée. Revenez dans l’application et redemandez votre code.
    </p>
    <p
      v-else
      role="status"
    >
      Connexion au carnet…
    </p>
  </main>
</template>

<style scoped lang="scss">
.mobile-challenge {
  max-width: 30rem;
  margin-inline: auto;
  padding: var(--space-5);

  h1 {
    font-size: var(--text-xl);
  }
}
</style>
