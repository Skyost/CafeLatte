<script setup lang="ts">
import { calendarEntryId } from '#shared/calendar-export'
import { NuxtLink } from '#components'
import { ArrowLeft, ArrowRight, BookOpen, KeyRound, Mail } from '@lucide/vue'
import { errorText } from '~/utils/planner'
import { durationLabel, rememberedWebSessionDays } from '@cafe-latte/web/instance'

const { purchase } = useNotebookBilling()
const props = defineProps<{ signup?: boolean }>()
const { mode, hasLocalNotebook, erasedNotice, email, requestCode, verifyCode, openLocal, logout, accountRequest, busy } = useWorkspace()
const route = useRoute()
const { instance, refresh: reloadInstance, paid, status, cycle, hasAnnual, price, period, notice }
  = usePublicOffer(route.query.formule === 'annuelle' ? 'annual' : 'monthly')
const challengeToken = ref(''), challengeAttempt = ref(0)
const rememberMe = ref(false)
const rememberDays = computed(() => rememberedWebSessionDays(instance.value?.durations))
const localOnly = computed(() => route.query.carnet === 'local')
const address = ref(''),
  code = ref(''),
  sent = ref(false),
  working = ref(false),
  message = ref('')
const date = new Date()
type Billing = { active: boolean }
const billing = ref<Billing>(),
  loadingBilling = ref(false)
const account = computed(() => mode.value === 'account')
const checkoutPath = computed(() => props.signup && paid.value && account.value && !localOnly.value)
const openingCarnet = computed(() => account.value && !localOnly.value && !message.value && (
  !props.signup || instance.value?.offer.mode === 'free' || (checkoutPath.value && billing.value?.active)
))
const disabled = computed(() => working.value || busy.value)
// Existing accounts can still sign in while new subscriptions are unavailable.
const canUseAccount = computed(() => instance.value?.emailLogin && (!props.signup || status.value === 'open'))
const title = computed(() => {
  if (localOnly.value) {
    return 'Le carnet de cet appareil'
  }
  if (openingCarnet.value) {
    return 'Ouverture du carnet…'
  }
  if (checkoutPath.value) {
    return 'Activer mon abonnement'
  }
  if (account.value) {
    return props.signup ? 'Mon inscription' : 'Retrouver mon carnet'
  }
  if (sent.value) {
    return 'Saisir le code'
  }
  return props.signup ? 'Créer mon carnet' : 'Retrouver mon carnet'
})
let check = 0
async function loadBilling() {
  const id = ++check
  billing.value = undefined
  if (!checkoutPath.value) {
    loadingBilling.value = false
    return
  }
  message.value = ''
  loadingBilling.value = true
  try {
    const result = await accountRequest<Billing>('billing')
    if (id === check) {
      billing.value = result
    }
  }
  catch (e) {
    if (id === check) {
      message.value = errorText(e)
    }
  }
  finally {
    if (id === check) {
      loadingBilling.value = false
    }
  }
}
watch(
  [checkoutPath, email],
  () => {
    message.value = ''
    void loadBilling()
  },
  { immediate: true }
)
async function task(work: () => Promise<unknown>) {
  if (working.value) {
    return
  }
  message.value = ''
  working.value = true
  try {
    await work()
  }
  catch (e) {
    message.value = errorText(e)
  }
  finally {
    working.value = false
  }
}
const nextPage = computed(() => {
  if (calendarEntryId(route.query.evenement)) {
    return '/carnet?evenement=' + route.query.evenement
  }
  return typeof route.query.suivant === 'string' && /^\/carnet\/(pronote|liens|compte|notes|ecran)$/.test(route.query.suivant) ? route.query.suivant : '/carnet'
})
watch(
  () => openingCarnet.value && !working.value,
  (ready) => {
    if (ready) {
      return navigateTo(nextPage.value, { replace: true })
    }
  },
  { immediate: true }
)
function submit() {
  return task(async () => {
    if (!sent.value) {
      if (instance.value?.turnstileSiteKey && !challengeToken.value) {
        return
      }
      try {
        await requestCode(address.value.trim(), challengeToken.value || undefined)
      }
      finally {
        challengeToken.value = ''
        challengeAttempt.value++
      }
      sent.value = true
      await nextTick()
      document.querySelector<HTMLInputElement>('#login-code')?.focus()
      return
    }
    await verifyCode(address.value.trim(), code.value.trim(), rememberMe.value && !!rememberDays.value)
  })
}
function resetCode() {
  sent.value = false
  rememberMe.value = false
  code.value = ''
  message.value = ''
}
function local() {
  return task(async () => {
    if (account.value) {
      await logout()
    }
    if (mode.value !== 'local') {
      await openLocal()
    }
    await navigateTo(nextPage.value)
  })
}
function chooseAccount() {
  return task(async () => {
    await logout()
    resetCode()
    address.value = ''
  })
}
function checkout() {
  return task(async () => {
    if (await purchase(cycle.value)) {
      billing.value = { active: true }
    }
  })
}
</script>

<template>
  <div class="public-width public-auth">
    <div class="auth-book">
      <CarnetCover :date="date" />
      <div class="auth-page">
        <div class="auth-intro">
          <div class="auth-symbol">
            <KeyRound v-if="sent" /><BookOpen v-else />
          </div>
          <h1>{{ title }}</h1>
          <p v-if="localOnly">
            Le carnet local est gratuit. Ses fiches restent dans ce navigateur. Ouvrez-le sur un appareil personnel.
          </p>
          <p v-else-if="account">
            Session ouverte avec {{ email }}.
          </p>
          <p v-else-if="sent">
            <template v-if="instance?.emailLoginRestricted">
              Si {{ address }} est autorisée sur ce serveur, vous recevrez un code.
            </template>
            <template v-else>
              Un code temporaire a été demandé pour {{ address }}.
            </template>
            <template v-if="instance?.durations">
              Il est valable {{ durationLabel(instance.durations.loginCodeMinutes, 'minute') }}.
            </template>
          </p>
          <p v-else-if="instance?.emailLoginRestricted">
            Ce carnet est réservé aux adresses e-mail autorisées par la personne qui héberge ce serveur.
          </p>
          <p v-else-if="props.signup">
            Vérifiez votre adresse e-mail pour retrouver vos cours sur vos appareils.
          </p>
          <p v-else>
            Recevez un code temporaire pour ouvrir votre carnet.
          </p>
        </div>
        <LatteMessage
          v-if="erasedNotice"
          severity="info"
        >
          {{ erasedNotice }}
        </LatteMessage>
        <template v-if="localOnly">
          <Button
            :disabled="disabled || mode === 'loading'"
            @click="local"
          >
            {{ account ? 'Quitter ma session et ouvrir le carnet local' : 'Ouvrir le carnet local'
            }}<ArrowRight :size="16" />
          </Button>
        </template>
        <template v-else-if="account">
          <template v-if="checkoutPath && !billing?.active">
            <p
              v-if="route.query.paiement === 'annule'"
              class="local-explainer"
            >
              Le paiement a été interrompu. Vous pouvez reprendre la souscription.
            </p>
            <p
              v-if="loadingBilling"
              role="status"
            >
              Vérification de votre abonnement…
            </p>
            <template v-else-if="billing && price">
              <div class="signup-offer">
                <span>Hébergement du carnet synchronisé</span>
                <BillingCyclePicker
                  v-if="hasAnnual"
                  v-model="cycle"
                  :disabled="disabled"
                />
                <strong>{{ price }}
                  <small v-if="period">{{ period }}</small></strong>
              </div>
              <Button
                :disabled="disabled"
                @click="checkout"
              >
                Souscrire à l’abonnement<ArrowRight :size="16" />
              </Button>
              <p class="auth-caption">
                L’abonnement contribue aux frais du serveur. Vous vérifierez le montant et la périodicité avant de confirmer le paiement. <NuxtLink to="/conditions">Conditions d’utilisation</NuxtLink>
              </p>
            </template>
            <LatteMessage
              v-else-if="notice"
              :severity="status === 'error' ? 'error' : 'info'"
            >
              {{ notice }}
            </LatteMessage>
            <Button
              v-else
              variant="outlined"
              :disabled="disabled"
              @click="loadBilling"
            >
              Réessayer
            </Button>
            <Button
              :to="nextPage"
              :as="NuxtLink"
              variant="link"
            >
              Consulter mon carnet<ArrowRight :size="15" />
            </Button>
          </template>
          <p
            v-else-if="status === 'loading' && props.signup"
            role="status"
          >
            Vérification de votre inscription…
          </p>
          <LatteMessage
            v-else-if="status === 'error' && props.signup"
            severity="error"
          >
            {{ notice }}
            <Button
              variant="link"
              @click="reloadInstance()"
            >
              Réessayer
            </Button>
          </LatteMessage>
          <Button
            v-else-if="!openingCarnet"
            :to="nextPage"
            :as="NuxtLink"
          >
            Ouvrir mon carnet<ArrowRight :size="16" />
          </Button>
          <Button
            v-if="!openingCarnet"
            variant="link"
            class="switch-account"
            :disabled="disabled"
            @click="chooseAccount"
          >
            Utiliser une autre adresse
          </Button>
        </template>
        <form
          v-else-if="canUseAccount"
          class="auth-form"
          @submit.prevent="submit"
        >
          <label
            v-if="!sent"
            for="login-email"
          >Adresse e-mail</label><label
            v-else
            for="login-code"
          >Code de connexion</label>
          <div
            v-if="!sent"
            class="input-with-icon"
          >
            <Mail :size="18" /><InputText
              id="login-email"
              v-model="address"
              type="email"
              autocomplete="email"
              placeholder="vous@exemple.fr"
              required
            />
          </div>
          <InputText
            v-else
            id="login-code"
            v-model="code"
            class="code-input"
            inputmode="numeric"
            pattern="[0-9]{6}"
            maxlength="6"
            autocomplete="one-time-code"
            placeholder="000000"
            required
          />
          <label
            v-if="sent && rememberDays"
            class="check-label"
          >
            <Checkbox
              v-model="rememberMe"
              binary
            />
            <span>Rester connecté pendant {{ durationLabel(rememberDays, 'day') }} sur mon appareil personnel</span>
          </label>
          <LoginChallenge
            v-if="!sent && instance?.turnstileSiteKey"
            :key="challengeAttempt"
            :site-key="instance.turnstileSiteKey"
            @token="challengeToken = $event"
          />
          <Button
            type="submit"
            :disabled="disabled || mode === 'loading' || (!sent && !!instance?.turnstileSiteKey && !challengeToken)"
          >
            {{ sent ? 'Vérifier le code' : 'Recevoir un code' }}<ArrowRight :size="16" />
          </Button>
          <p
            v-if="!sent"
            class="auth-caption"
          >
            Consultez la <NuxtLink to="/confidentialite">politique de confidentialité</NuxtLink> et
            <NuxtLink to="/conditions">les conditions d’utilisation</NuxtLink>.
          </p>
          <Button
            v-if="sent"
            variant="link"
            type="button"
            @click="resetCode"
          >
            <ArrowLeft :size="15" />Modifier l’adresse ou redemander un code
          </Button>
        </form>
        <LatteMessage
          v-else-if="notice"
          :severity="status === 'error' ? 'error' : 'info'"
        >
          {{ notice }} Le carnet local reste accessible sur ce navigateur.
          <Button
            v-if="status === 'error'"
            variant="link"
            @click="reloadInstance()"
          >
            Réessayer
          </Button>
        </LatteMessage>
        <p
          v-else
          class="local-explainer"
          role="status"
        >
          Vérification de la connexion…
        </p>
        <LatteMessage
          v-if="message"
          severity="error"
        >
          {{ message }}
        </LatteMessage>
        <div
          v-if="!localOnly && !account && hasLocalNotebook !== undefined"
          class="auth-local"
          :class="{ 'local-first': !canUseAccount }"
        >
          <button
            type="button"
            :class="canUseAccount ? 'text-button' : 'button primary'"
            :disabled="disabled || mode === 'loading'"
            @click="local"
          >
            {{ hasLocalNotebook ? 'Retrouver mon carnet local' : 'Créer un carnet local'
            }}<ArrowRight :size="15" />
          </button><small>Gratuit, avec les fiches sur cet appareil.</small>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/typography';
@use '@cafe-latte/web/styles/breakpoints' as *;

.auth-book {
  position: relative;
  display: grid;
  grid-template-columns: 1fr 1.05fr;
  max-width: 1030px;
  margin: clamp(var(--space-5), 6vh, 85px) auto 0;
  isolation: isolate;
  border: 1px solid var(--control-border);
  border-radius: var(--radius-lg) 19px 19px var(--radius-lg);
  background: var(--page);
  box-shadow:
    0 4px 0 -1px var(--panel-tint),
    0 5px 0 var(--control-border),
    0 8px 0 -1px var(--foam),
    0 9px 0 var(--control-border),
    0 23px 45px -30px color-mix(in srgb, var(--shadow) 47%, transparent);
}

.auth-page {
  padding: clamp(var(--space-8), 5vw, 68px);
  display: flex;
  flex-direction: column;
  justify-content: center;
}

.auth-symbol {
  width: 46px;
  height: 46px;
  margin-bottom: var(--space-5);
}

.auth-intro {
  h1 {
    font-size: clamp(2.3rem, 3.6vw, 3rem);
    line-height: 1.06;
  }

  p {
    margin: var(--space-3) 0 var(--space-6);
    color: var(--muted);
    max-width: 38ch;
    overflow-wrap: anywhere;
  }
}

.auth-form {
  display: grid;
  gap: var(--space-2);

  > .button {
    margin-top: var(--space-2);
    width: 100%;
    justify-content: space-between;
    padding-block: var(--space-3);
  }
}

.auth-local {
  display: grid;
  gap: var(--space-1);
  border-top: 1px solid var(--line);
  margin-top: var(--space-6);
  padding-top: var(--space-5);

  .text-button {
    gap: var(--space-3);
  }
}

.code-input {
  letter-spacing: 0.32em;
}

.local-explainer {
  padding: var(--space-3) var(--space-4);
  border-left: 3px solid var(--caramel);
  color: var(--muted);
  font-size: var(--text-md);
  line-height: 1.55;
  background: var(--panel-tint);
}

.auth-local.local-first {
  margin-top: var(--space-5);
  padding-top: 0;
  border: 0;
}

.local-first .button {
  justify-content: space-between;
  padding-block: var(--space-3);
}

@media (width <= #{$lg}) {
  .auth-page {
    padding: var(--space-8);
  }
}

@media (width <= #{$compact}) {
  .auth-book {
    grid-template-columns: 1fr;
    margin: var(--space-2) auto 0;
    max-width: 470px;
  }

  .auth-page {
    padding: var(--space-8) var(--space-6) var(--space-6);
  }

  .auth-symbol {
    display: none;
  }

  .auth-intro {
    h1 {
      font-size: 2.35rem;
    }

    p {
      margin: var(--space-2) 0 var(--space-5);
    }
  }

  .auth-local {
    margin-top: var(--space-5);
    padding-top: var(--space-4);
  }
}

.public-auth {
  padding: clamp(35px, 6.5vw, 80px) 0 clamp(50px, 8vw, 100px);

  .auth-book {
    margin: 0 auto;
  }

  .auth-page > .button {
    width: 100%;
    justify-content: space-between;
  }

  .auth-page > .text-button {
    margin-top: var(--space-3);
  }

  .auth-page > .alert {
    margin-top: var(--space-3);
  }
}

.signup-offer {
  margin: var(--space-4) 0;
  padding: var(--space-3) var(--space-4);
  display: grid;
  gap: var(--space-2);
  border: 1px solid var(--line);
  background: var(--panel-tint);
  border-radius: var(--radius-md);

  > span {
    font-size: var(--text-sm);
    color: var(--muted);
  }

  strong {
    @include typography.menu-type;

    font-size: var(--text-2xl);
    line-height: 1.1;
  }

  small {
    font: 500 0.9rem var(--sans);
    letter-spacing: 0;
  }
}

.auth-caption {
  font-size: var(--text-sm);
  line-height: 1.5;
  color: var(--muted);

  a {
    text-decoration: underline;
  }
}

@media (width <= #{$public-wide}) {
  .public-auth .auth-page {
    padding: var(--space-8);
  }
}

@media (width <= #{$public-compact}) {
  .public-auth {
    padding-block: var(--space-8) 50px;

    .auth-page {
      padding: var(--space-6);
    }

    .auth-book {
      max-width: 560px;
    }
  }
}

@media (width <= #{$sm}) {
  .public-auth {
    .auth-page {
      padding: var(--space-6) var(--space-5);
    }

    .auth-book {
      width: 100%;
    }
  }
}
</style>
