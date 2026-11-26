<script setup lang="ts">
import { ExternalLink, RefreshCw, QrCode, KeyRound, School, CircleUserRound, RotateCw, Unlink } from '@lucide/vue'
import type { TeacherQr } from '#shared/teacher-qr'
import { teacherPortal } from '#shared/pronote-portal'
import { errorText } from '~/utils/planner'

const { accountRequest, reloadItems, feedConnected, schoolCalendar } = useWorkspace()
const route = useRoute()
type State = {
  entPortals?: {
    id: string
    name: string
    url: string
  }[]
  native: boolean
  schools: {
    portal: string
    label: string
  }[]
  portal: string
}
const state = ref<State>(),
  portal = ref(''),
  method = ref<'qr' | 'password' | 'ent'>('qr'),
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
const ent = ref('')
const selectedEnt = computed(() => state.value?.entPortals?.find(provider => provider.id === ent.value))
const schoolPortal = computed(() => {
  try {
    return teacherPortal(portal.value).href
  }
  catch {
    return ''
  }
})
const entPortal = computed(() => selectedEnt.value?.url || schoolPortal.value)
const methods = [
  { id: 'qr', label: 'QR code', icon: QrCode },
  { id: 'password', label: 'Identifiant PRONOTE', icon: KeyRound },
  { id: 'ent', label: 'ENT', icon: School }
] as const
function clearSecrets() {
  qr.value = undefined
  qrCode.value = ''
  pin.value = ''
  password.value = ''
  challenge.value = ''
  challengePortal.value = ''
}
function selectMethod(id: typeof method.value) {
  clearSecrets()
  method.value = id
  message.value = ''
}
function chooseQr(value: TeacherQr) {
  qr.value = value
  message.value = ''
}
function toggleReconnect() {
  clearSecrets()
  reconnect.value = !reconnect.value
}
function pick(value: string) {
  clearSecrets()
  reconnect.value = false
  selected.value = value
  ent.value = ''
  portal.value = value
  confirmUnlink.value = false
  message.value = ''
}
async function status(prefer = selected.value) {
  state.value = await accountRequest<State>('integrations/teacher')
  schoolCalendar.value = state.value.schools.length > 0
  selected.value = state.value.schools.some(s => s.portal === prefer)
    ? prefer
    : state.value.portal
  portal.value = selected.value
}
async function action(kind: 'pair' | 'calendar' | 'unlink') {
  busy.value = true
  message.value = ''
  failed.value = false
  try {
    if (kind === 'pair') {
      const action = challenge.value ? 'devicePin' : method.value === 'qr' ? 'deviceQr' : 'devicePassword'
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
      const result = await accountRequest<{ changed: number }>('integrations/pronote/refresh', 'POST', {
        force: true,
        portal: selected.value
      })
      await reloadItems()
      message.value = result.changed + ' cours ajouté(s) ou actualisé(s).'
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
    if (kind === 'pair' && challenge.value) clearSecrets()
    password.value = ''
    pin.value = ''
    failed.value = true
    message.value = errorText(e)
  }
  finally {
    busy.value = false
  }
}
onMounted(() => {
  const school = typeof route.query.etablissement === 'string' ? route.query.etablissement : ''
  return status(school).then(() => {
    if (school && selectedSchool.value?.portal === school) reconnect.value = true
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
      <label
        v-if="state.schools.length"
        class="school-picker"
      ><span id="teacher-school-label">Établissement</span>
        <select
          aria-labelledby="teacher-school-label"
          :value="selected"
          :disabled="busy"
          @change="pick(($event.target as HTMLSelectElement).value)"
        >
          <option
            v-for="s in state.schools"
            :key="s.portal"
            :value="s.portal"
          >
            {{ hostOf(s.portal) }}
          </option>
          <option value="">Ajouter un établissement…</option>
        </select>
      </label>
      <div
        v-if="selectedSchool"
        class="teacher-identity"
      >
        <CircleUserRound
          :size="28"
          aria-hidden="true"
        />
        <div><strong>{{ selectedSchool.label }}</strong><span>{{ reconnect ? 'Choisissez un mode pour renouveler la connexion' : 'Compte professeur lié' }}</span></div>
      </div>
      <template v-if="!selectedSchool || reconnect">
        <p>
          La liaison est facultative. Le serveur Café Latte conserve un jeton chiffré pour retrouver le cahier
          de votre établissement. <NuxtLink to="/confidentialite#pronote">Données de la liaison</NuxtLink>
        </p>
        <fieldset
          class="login-methods"
          :disabled="busy"
        >
          <legend>Mode de connexion</legend>
          <div class="seg">
            <button
              v-for="m in methods"
              :key="m.id"
              type="button"
              :class="{ selected: method === m.id }"
              :aria-pressed="method === m.id"
              @click="selectMethod(m.id)"
            >
              <component
                :is="m.icon"
                :size="17"
              />{{ m.label }}
            </button>
          </div>
        </fieldset>
        <form
          v-if="challenge"
          @submit.prevent="action('pair')"
        >
          <label>PIN de sécurité du compte PRONOTE<input
            v-model="pin"
            type="password"
            inputmode="numeric"
            pattern="[0-9]{4,6}"
            autocomplete="off"
            required
            autofocus
          ></label>
          <p>PRONOTE demande le PIN personnel de votre compte pour autoriser Café Latte.</p>
          <button
            class="button primary"
            :disabled="busy"
          >
            Vérifier le PIN
          </button><button
            class="text-button"
            type="button"
            @click="clearSecrets"
          >
            Recommencer
          </button>
        </form>
        <form
          v-else
          @submit.prevent="method !== 'ent' && action('pair')"
        >
          <template v-if="method === 'qr'">
            <TeacherQrInput
              v-if="!qr"
              @read="chooseQr"
            />
            <template v-else>
              <p><strong>QR professeur lu</strong><br>{{ hostOf(qr.url) }}</p>
              <label>Code temporaire du QR<input
                v-model="qrCode"
                type="password"
                inputmode="numeric"
                pattern="[0-9]{4}"
                maxlength="4"
                required
                autocomplete="off"
                autofocus
              ></label><button
                type="button"
                class="text-button"
                @click="clearSecrets"
              >
                Choisir un autre QR
              </button>
            </template>
          </template>
          <template v-else>
            <label v-if="!selectedSchool">Code UAI ou adresse du portail PRONOTE<input
              v-model="portal"
              type="text"
              autocapitalize="none"
              spellcheck="false"
              required
              placeholder="0000001A"
            ></label>
            <template v-if="method === 'password'">
              <label>Identifiant PRONOTE<input
                v-model="username"
                required
                autocomplete="username"
                autocapitalize="none"
                spellcheck="false"
              ></label><label>Mot de passe PRONOTE<input
                v-model="password"
                type="password"
                required
                autocomplete="current-password"
              ></label><p>
                Avec ce mode, votre identifiant et votre mot de passe transitent par le serveur Café Latte.
                Vérifiez que cet usage est autorisé avant de les saisir.
              </p>
            </template>
            <label v-if="method === 'ent' && state.entPortals?.length">Portail de connexion
              <select v-model="ent">
                <option value="">Redirection automatique par PRONOTE</option>
                <option
                  v-for="provider in state.entPortals"
                  :key="provider.id"
                  :value="provider.id"
                >{{ provider.name }}</option>
              </select>
            </label>
            <p v-if="method === 'ent'">
              Dans votre ENT, ouvrez PRONOTE et générez un QR d’ajout de compte depuis votre Espace Professeurs.
              Revenez dans Café Latte pour l’importer avec son code temporaire.
            </p>
          </template>
          <button
            v-if="method === 'qr' ? !!qr : method === 'password'"
            type="submit"
            class="button primary"
            :disabled="busy"
          >
            {{ busy ? 'Connexion en cours…' : 'Relier mon compte professeur' }}
          </button>
          <template v-if="method === 'ent'">
            <a
              v-if="entPortal"
              :href="entPortal"
              class="button"
              target="_blank"
              rel="noopener noreferrer"
            >
              {{ selectedEnt ? 'Ouvrir mon ENT' : 'Ouvrir mon portail professeur' }} <ExternalLink :size="16" />
            </a>
            <button
              type="button"
              class="button primary"
              @click="selectMethod('qr')"
            >
              Importer mon QR professeur
            </button>
          </template>
        </form>
      </template>
      <div
        v-if="selectedSchool && !reconnect"
        class="teacher-actions"
      >
        <button
          class="button primary"
          type="button"
          :disabled="busy"
          @click="action('calendar')"
        >
          <RefreshCw :size="16" />Rafraîchir la liste des cours
        </button>
      </div>
      <div
        v-if="selectedSchool"
        class="teacher-tools"
      >
        <button
          v-if="selectedSchool"
          type="button"
          class="text-button"
          :aria-expanded="reconnect"
          :disabled="busy"
          @click="toggleReconnect"
        >
          <RotateCw :size="15" />{{ reconnect ? 'Masquer les modes de connexion' : 'Renouveler la connexion' }}
        </button>
        <button
          v-if="selectedSchool && !confirmUnlink"
          class="text-button unlink"
          :disabled="busy"
          @click="confirmUnlink = true"
        >
          <Unlink :size="15" />Dissocier cet établissement
        </button>
        <template v-if="confirmUnlink">
          <p>Les cours resteront dans le carnet. Leur synchronisation sera interrompue.</p>
          <button
            class="button danger"
            :disabled="busy"
            @click="action('unlink')"
          >
            Confirmer la dissociation
          </button><button
            class="text-button"
            @click="confirmUnlink = false"
          >
            Annuler
          </button>
        </template>
      </div>
    </template>
    <p v-else-if="state">
      La connexion professeur est indisponible sur ce serveur.
    </p>
    <p
      v-if="message"
      :role="failed ? 'alert' : 'status'"
      :class="{ alert: failed }"
    >
      {{ message }}
    </p>
  </div>
</template>

<style scoped lang="scss">
.teacher-link {
  display: grid;
  gap: 1.25rem;
  min-width: 0;

  form {
    display: grid;
    gap: 0.95rem;
    max-width: 36rem;
  }

  label {
    display: grid;
    gap: 0.45rem;
  }
}

.school-picker select {
  width: 100%;
  min-width: 0;
}

.teacher-identity {
  display: flex;
  gap: 0.85rem;
  align-items: center;
  padding: 1rem 1.15rem;
  background: var(--panel-tint);
  color: var(--espresso);
  border-radius: 0.75rem;

  div {
    display: grid;
    min-width: 0;
    gap: 0.15rem;
  }

  strong {
    overflow-wrap: anywhere;
  }

  span {
    font-size: 0.84rem;
    color: var(--roast);
  }
}

.teacher-actions,
.teacher-tools {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 0.65rem 0.9rem;
}

.teacher-link .button {
  margin: 0;
  width: fit-content;
}

.teacher-tools {
  border-top: 1px solid var(--line);
  padding-top: 0.85rem;
  justify-content: space-between;

  p {
    flex-basis: 100%;
  }

  .text-button {
    display: inline-flex;
    align-items: center;
    gap: 0.45rem;
    padding: 0.45rem 0;
    text-align: left;
  }

  .unlink {
    color: var(--danger);
  }
}

@media (width <= 540px) {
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
    font-weight: 600;
    margin-bottom: 0.5rem;
  }

  // The modes share the agenda's segmented control: a choice, distinct from the action buttons.
  .seg {
    flex-wrap: wrap;
    max-width: 100%;
  }

  button {
    display: inline-flex;
    align-items: center;
    gap: 0.45rem;
    padding: 0.5rem 0.85rem;
    min-height: 38px;
  }
}

.teacher-link p {
  max-width: 58ch;
}
</style>
