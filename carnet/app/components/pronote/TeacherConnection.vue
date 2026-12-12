<script setup lang="ts">
import { RefreshCw, QrCode, KeyRound, CircleUserRound, RotateCw, Unlink } from '@lucide/vue'
import type { EntPortal } from '#shared/ent-portals'
import type { TeacherQr } from '#shared/teacher-qr'
import { isJournalBusy } from '~/utils/api-response'
import { errorText } from '~/utils/planner'

const { accountRequest, reloadItems, refreshFeed, feedConnected, schoolCalendar, acknowledgeError } = useWorkspace()
const route = useRoute()
type State = {
  entPortals?: EntPortal[]
  native: boolean
  schools: {
    portal: string
    label: string
    challenge?: string
    renewalRequired?: boolean
  }[]
  portal: string
}
const state = ref<State>(),
  portal = ref(''),
  method = ref<'qr' | 'password'>('qr'),
  qr = shallowRef<TeacherQr>(),
  qrCode = ref(''),
  password = ref(''),
  username = ref(''),
  pin = ref(''),
  challenge = ref(''),
  challengePortal = ref(''),
  busy = ref(false),
  message = ref(''),
  failed = ref(false),
  confirmUnlink = ref(false)
function hostOf(portal: string) {
  return new URL(portal).host
}
const selected = ref(''), reconnect = ref(false)
const selectedSchool = computed(() => state.value?.schools.find(s => s.portal === selected.value))
const schoolOptions = computed(() => [
  ...(state.value?.schools ?? []).map(s => ({
    label: hostOf(s.portal) + (s.renewalRequired ? ' — à renouveler' : ''),
    value: s.portal
  })),
  { label: 'Ajouter un établissement…', value: '' }
])
const methods = [
  { value: 'qr' as const, label: 'QR code', icon: QrCode },
  { value: 'password' as const, label: 'Identifiant PRONOTE', icon: KeyRound }
]
function clearSecrets() {
  qr.value = undefined
  qrCode.value = ''
  pin.value = ''
  password.value = ''
  challenge.value = ''
  challengePortal.value = ''
}
function selectMethod(id: typeof method.value) {
  if (method.value === id) {
    return
  }
  clearSecrets()
  method.value = id
  message.value = ''
}
function chooseQr(value: TeacherQr) {
  qr.value = value
  message.value = ''
}
function restartPairing() {
  clearSecrets()
  message.value = ''
}
/** Offer the required step for this school without attempting another provider login. */
function resumeConnection() {
  const school = selectedSchool.value
  reconnect.value = Boolean(school?.challenge || school?.renewalRequired)
  if (school?.challenge) {
    challenge.value = school.challenge
    challengePortal.value = school.portal
  }
}
function toggleReconnect() {
  restartPairing()
  reconnect.value = !reconnect.value
}
function pick(value: string) {
  clearSecrets()
  selected.value = value
  portal.value = value
  resumeConnection()
  confirmUnlink.value = false
  message.value = ''
}
async function status(prefer = selected.value) {
  state.value = await accountRequest<State>('integrations/teacher')
  schoolCalendar.value = state.value.schools.length > 0
  const { schools } = state.value
  selected.value = schools.find(s => s.portal === prefer)?.portal
    ?? schools.find(s => s.challenge || s.renewalRequired)?.portal
    ?? state.value.portal
  portal.value = selected.value
  resumeConnection()
}
async function action(kind: 'pair' | 'calendar' | 'unlink') {
  busy.value = true
  message.value = ''
  failed.value = false
  try {
    if (kind === 'pair') {
      const action = challenge.value ? 'devicePin' : method.value === 'qr' ? 'deviceQr' : 'devicePassword'
      // Changing schools leaves the prompt available. Submitting the PIN consumes it.
      if (action === 'devicePin' && selectedSchool.value?.challenge === challenge.value) {
        delete selectedSchool.value.challenge
      }
      const result = await accountRequest<{
        challenge?: string
        portal: string
        changed?: number
        notice?: string
      }>(
        'integrations/teacher',
        'POST',
        action === 'devicePin'
          ? { action, portal: challengePortal.value, challenge: challenge.value, pin: pin.value }
          : action === 'deviceQr'
            ? { action, qr: qr.value, code: qrCode.value }
            : {
                action,
                portal: portal.value.trim(),
                username: username.value.trim(),
                password: password.value
              }
      )
      clearSecrets()
      if (result.challenge) {
        challenge.value = result.challenge
        challengePortal.value = result.portal
        return
      }
      feedConnected.value = true
      reconnect.value = false
      await status(result.portal)
      await reloadItems()
      message.value
        = result.notice
          || 'Compte professeur relié. ' + (result.changed || 0) + ' cours ajouté(s) ou actualisé(s).'
    }
    else if (kind === 'calendar') {
      message.value = (await refreshFeed(true, selected.value)).message
    }
    else {
      await accountRequest('integrations/teacher', 'POST', { action: 'unlink', portal: selected.value })
      feedConnected.value = (await accountRequest<{ connected: boolean }>('integrations/pronote')).connected
      confirmUnlink.value = false
      message.value = 'Compte dissocié.'
      await status()
    }
  }
  catch (e) {
    acknowledgeError(e)
    failed.value = !isJournalBusy(e)
    if (failed.value) {
      if (kind === 'pair' && challenge.value) {
        clearSecrets()
      }
      password.value = ''
      pin.value = ''
    }
    message.value = errorText(e)
  }
  finally {
    busy.value = false
  }
}
onMounted(() => {
  const school = typeof route.query.etablissement === 'string' ? route.query.etablissement : ''
  return status(school).then(() => {
    if (school && selectedSchool.value?.portal === school) {
      reconnect.value = true
    }
  }).catch((e) => {
    failed.value = true
    message.value = errorText(e)
  })
})
</script>

<template>
  <div
    class="teacher-link"
    :aria-busy="busy"
  >
    <template v-if="state?.native">
      <LatteSelect
        v-if="state.schools.length"
        :model-value="selected"
        label="Établissement"
        :options="schoolOptions"
        :disabled="busy"
        @update:model-value="pick"
      />
      <LatteMessage
        v-if="selectedSchool?.renewalRequired && !challenge"
        severity="info"
      >
        <span><strong>{{ selectedSchool.label }}</strong><br>PRONOTE a refusé la connexion enregistrée. Renouvelez-la pour accéder au cahier de textes.</span>
      </LatteMessage>
      <div
        v-else-if="selectedSchool"
        class="teacher-identity"
      >
        <CircleUserRound
          :size="28"
          aria-hidden="true"
        />
        <div>
          <strong>{{ selectedSchool.label }}</strong>
          <span v-if="challenge">Confirmation de l’appareil</span>
          <span v-else>{{ reconnect ? 'Choisissez un mode pour renouveler la connexion' : 'Compte professeur lié' }}</span>
        </div>
      </div>
      <template v-if="!selectedSchool || reconnect">
        <p v-if="!challenge">
          La liaison est facultative. Le serveur Café Latte conserve un jeton chiffré pour retrouver le cahier
          de votre établissement. <NuxtLink to="/confidentialite#pronote">Données de la liaison</NuxtLink>
        </p>
        <fieldset
          v-if="!challenge"
          class="login-methods"
          :disabled="busy"
        >
          <legend>Mode de connexion</legend>
          <IconChoiceGroup
            :model-value="method"
            label="Mode de connexion"
            :options="methods"
            @update:model-value="selectMethod"
          />
        </fieldset>
        <form
          v-if="challenge"
          @submit.prevent="action('pair')"
        >
          <label>PIN de sécurité du compte PRONOTE<InputText
            v-model="pin"
            type="password"
            inputmode="numeric"
            pattern="[0-9]{4,6}"
            autocomplete="off"
            required
            autofocus
          /></label>
          <p>PRONOTE demande le PIN personnel de votre compte pour autoriser Café Latte.</p>
          <div class="actions pin-actions">
            <Button
              type="submit"
              :disabled="busy"
            >
              Vérifier le PIN
            </Button>
            <Button
              variant="outlined"
              type="button"
              :disabled="busy"
              @click="restartPairing"
            >
              Recommencer
            </Button>
          </div>
        </form>
        <form
          v-else
          @submit.prevent="(qr || method === 'password') && action('pair')"
        >
          <template v-if="method === 'qr'">
            <TeacherQrInput
              v-if="!qr"
              @read="chooseQr"
            />
            <template v-else>
              <div class="qr-summary">
                <p><strong>QR professeur lu</strong><br>{{ hostOf(qr.url) }}</p>
                <Button
                  type="button"
                  variant="outlined"
                  class="pairing-secondary"
                  :disabled="busy"
                  @click="restartPairing"
                >
                  <RotateCw
                    :size="14"
                    aria-hidden="true"
                  />Choisir un autre QR
                </Button>
              </div>
              <label>Code temporaire du QR<InputText
                v-model="qrCode"
                type="password"
                inputmode="numeric"
                pattern="[0-9]{4}"
                maxlength="4"
                required
                autocomplete="off"
                autofocus
              /></label>
            </template>
          </template>
          <template v-else>
            <label v-if="!selectedSchool">Code UAI ou adresse du portail PRONOTE<InputText
              v-model="portal"
              type="text"
              autocapitalize="none"
              spellcheck="false"
              required
              placeholder="0000001A"
            /></label>
            <label>Identifiant PRONOTE<InputText
              v-model="username"
              required
              autocomplete="username"
              autocapitalize="none"
              spellcheck="false"
            /></label><label>Mot de passe PRONOTE<InputText
              v-model="password"
              type="password"
              required
              autocomplete="current-password"
            /></label><p>
              Avec ce mode, votre identifiant et votre mot de passe transitent par le serveur Café Latte.
              Vérifiez que cet usage est autorisé avant de les saisir.
            </p>
          </template>
          <Button
            v-if="qr || method === 'password'"
            type="submit"
            :disabled="busy"
          >
            {{ busy ? 'Connexion en cours…' : 'Relier mon compte professeur' }}
          </Button>
        </form>
      </template>
      <div
        v-if="selectedSchool && !reconnect"
        class="teacher-actions"
      >
        <Button
          type="button"
          :disabled="busy"
          @click="action('calendar')"
        >
          <RefreshCw :size="16" />Rafraîchir la liste des cours
        </Button>
      </div>
    </template>
    <p v-else-if="state">
      La connexion professeur est indisponible sur ce serveur.
    </p>
    <ActionFeedback
      :message="message"
      :failed="failed"
    />
    <TeacherQrHelp
      v-if="state?.native && (!selectedSchool || reconnect) && method === 'qr' && !qr && !challenge"
      :key="selected"
      :school="portal"
      :linked="!!selectedSchool"
      :portals="state.entPortals"
    />
    <div
      v-if="state?.native && selectedSchool"
      class="teacher-tools"
    >
      <Button
        type="button"
        variant="link"
        :aria-expanded="reconnect"
        :disabled="busy"
        @click="toggleReconnect"
      >
        <RotateCw :size="15" />{{ reconnect ? 'Masquer les modes de connexion' : 'Renouveler la connexion' }}
      </Button>
      <Button
        v-if="!confirmUnlink"
        severity="danger"
        variant="link"
        :disabled="busy"
        @click="confirmUnlink = true"
      >
        <Unlink :size="15" />Dissocier cet établissement
      </Button>
      <template v-if="confirmUnlink">
        <p>Les cours resteront dans le carnet. Leur synchronisation sera interrompue.</p>
        <Button
          severity="danger"
          :disabled="busy"
          @click="action('unlink')"
        >
          Confirmer la dissociation
        </Button><Button
          variant="link"
          @click="confirmUnlink = false"
        >
          Annuler
        </Button>
      </template>
    </div>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.teacher-link {
  display: grid;
  gap: var(--space-5);
  min-width: 0;

  form {
    display: grid;
    gap: var(--space-4);
    max-width: 36rem;
  }

  label {
    display: grid;
    gap: var(--space-2);
  }
}

.qr-summary {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-2) var(--space-4);

  p {
    margin: 0;
    overflow-wrap: anywhere;
  }
}

.pairing-secondary {
  min-height: 32px;
  padding: var(--space-1) var(--space-3);
  font-size: var(--text-md);
  font-weight: var(--weight-medium);
}

.teacher-identity {
  display: flex;
  gap: var(--space-3);
  align-items: center;
  padding: var(--space-4) var(--space-5);
  background: var(--panel-tint);
  color: var(--espresso);
  border-radius: var(--radius-lg);

  div {
    display: grid;
    min-width: 0;
    gap: 0.15rem;
  }

  strong {
    overflow-wrap: anywhere;
  }

  span {
    font-size: var(--text-sm);
    color: var(--roast);
  }
}

.teacher-actions,
.teacher-tools {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: var(--space-3) var(--space-4);
}

.teacher-link .button {
  margin: 0;
  width: fit-content;
}

.pin-actions {
  max-width: 22rem;

  .button {
    flex: 1 1 10rem;
  }
}

.teacher-tools {
  border-top: 1px solid var(--line);
  padding-top: var(--space-3);
  justify-content: space-between;

  p {
    flex-basis: 100%;
  }

  .text-button {
    display: inline-flex;
    align-items: center;
    gap: var(--space-2);
    padding: var(--space-2) 0;
    text-align: left;
  }
}

@media (width <= #{$md}) {
  .teacher-actions {
    display: grid;

    .button {
      justify-content: center;
      width: 100%;
    }
  }
}

.login-methods {
  padding: 0;
  border: 0;
  margin: 0;
  min-width: 0;

  legend {
    font-weight: var(--weight-semibold);
    margin-bottom: var(--space-2);
  }
}

.teacher-link p {
  max-width: 58ch;
}
</style>
