<script setup lang="ts">
import { NuxtLink } from '#components'
import { ArrowRight, BookOpen, CalendarDays, Check, ChevronRight, Copy, HardDrive, LogOut, School, Smartphone } from '@lucide/vue'

defineProps<{
  schools?: {
    portal: string
  }[]
  teacherFailed: boolean
}>()
defineEmits<{ leave: [] }>()
const { mode, email, busy } = useWorkspace()
const { signIn } = useCarnetLinks()
const { carnetVersion, siteOrigin } = useAppConfig()
const { data: instance } = usePublicInstance()
const online = computed(() => mode.value === 'account')
const range = useAgendaRange()
const zone = useHolidayZone()
const calendarOpen = ref(false)
const theme = useTheme()
const themes = [
  { label: 'Automatique', value: 'auto' },
  { label: 'Clair', value: 'light' },
  { label: 'Sombre', value: 'dark' }
]
const url = useRequestURL()
const origin = url.origin
const loopback = ['localhost', '[::1]'].includes(url.hostname) || url.hostname.startsWith('127.')
const copyNotice = ref('')
const hostOf = (portal: string) => new URL(portal).host

async function copyOrigin() {
  try {
    await navigator.clipboard.writeText(origin)
    copyNotice.value = 'Adresse copiée.'
  }
  catch {
    copyNotice.value = 'Sélectionnez l’adresse pour la copier.'
  }
}
</script>

<template>
  <div class="account-overview">
    <section class="account-identity">
      <span class="account-emblem"><BookOpen :size="28" /></span>
      <div class="identity-text">
        <div class="identity-heading">
          <h2>{{ online ? 'Carnet synchronisé' : 'Carnet local' }}</h2>
          <small>Version {{ carnetVersion }}</small>
        </div>
        <p>{{ online ? email : 'Enregistré dans ce navigateur, sur cet appareil.' }}</p>
      </div>
      <button
        class="end-session"
        :disabled="busy"
        @click="$emit('leave')"
      >
        <LogOut :size="16" />{{ online ? 'Se déconnecter' : 'Fermer le carnet local' }}
      </button>
    </section>

    <InstanceBilling v-if="online" />

    <div class="account-cards">
      <section class="account-card">
        <h2><HardDrive :size="20" />Sur cet appareil</h2>
        <div class="preference">
          <div>
            <h3>Vue de l’agenda</h3>
            <p>Le carnet retient la dernière vue choisie dans ce navigateur.</p>
          </div>
          <SelectButton
            v-model="range"
            :options="agendaRangeOptions"
            option-label="label"
            option-value="value"
            :allow-empty="false"
            aria-label="Vue de l’agenda"
          />
        </div>
        <div class="preference">
          <button
            type="button"
            class="calendar-setting"
            aria-haspopup="dialog"
            :aria-expanded="calendarOpen"
            @click="calendarOpen = true"
          >
            <span class="calendar-icon"><CalendarDays
              :size="19"
              aria-hidden="true"
            /></span>
            <span>
              <strong>Calendrier scolaire</strong>
              <small>{{ zone || 'Choisir ma zone de vacances' }}</small>
            </span>
            <ChevronRight
              :size="17"
              aria-hidden="true"
            />
          </button>
          <LatteDialog
            v-model:visible="calendarOpen"
            title="Calendrier scolaire"
          >
            <SchoolCalendarFields v-if="calendarOpen" />
          </LatteDialog>
        </div>
        <div class="preference">
          <div>
            <h3>Apparence</h3>
            <p>Automatique suit le réglage clair ou sombre de l’appareil.</p>
          </div>
          <SelectButton
            v-model="theme"
            :options="themes"
            option-label="label"
            option-value="value"
            :allow-empty="false"
            aria-label="Apparence"
          />
        </div>
      </section>

      <section
        v-if="online"
        class="account-card"
      >
        <h2><School :size="20" />PRONOTE</h2>
        <p
          v-if="teacherFailed"
          role="status"
        >
          La liste des établissements est indisponible.
        </p>
        <p
          v-else-if="!schools"
          role="status"
        >
          Lecture des établissements…
        </p>
        <template v-else-if="schools.length">
          <h3>{{ schools.length > 1 ? 'Établissements liés' : 'Établissement lié' }}</h3>
          <ul class="school-list">
            <li
              v-for="school in schools"
              :key="school.portal"
            >
              {{ hostOf(school.portal) }}
            </li>
          </ul>
        </template>
        <p v-else>
          Reliez votre établissement pour retrouver vos cours et votre cahier de textes.
        </p>
        <Button
          :as="NuxtLink"
          variant="link"
          to="/carnet/pronote"
        >
          {{ schools?.length || teacherFailed || !schools ? 'Ouvrir PRONOTE' : 'Relier un établissement' }}<ArrowRight :size="16" />
        </Button>
      </section>

      <section
        v-else
        class="account-card"
      >
        <h2><Smartphone :size="20" />Sur plusieurs appareils</h2>
        <p>Avec un compte Café Latte, vos fiches vous suivent d’un appareil à l’autre. Le carnet local reste distinct.</p>
        <ul class="account-perks">
          <li><Check :size="15" />Le même agenda sur ordinateur et sur téléphone</li>
          <li><Check :size="15" />Des rappels avant vos cours dans l’application mobile</li>
          <li><Check :size="15" />La liaison facultative avec le cahier de textes PRONOTE</li>
        </ul>
        <Button
          v-if="instance?.emailLogin"
          :as="NuxtLink"
          variant="link"
          :to="{ path: signIn, query: { suivant: '/carnet/compte' } }"
        >
          Se connecter par e-mail<ArrowRight :size="16" />
        </Button>
        <Button
          v-else-if="siteOrigin"
          as="a"
          variant="link"
          :href="siteOrigin + '/faq'"
        >
          Consulter la FAQ<ArrowRight :size="16" />
        </Button>
      </section>
    </div>

    <section
      v-if="online"
      class="account-card instance-address"
    >
      <div>
        <h2><Smartphone :size="20" />Connecter l’application mobile</h2>
        <p v-if="loopback">
          Cette adresse est locale à l’ordinateur. Pour connecter un téléphone, le serveur doit aussi disposer d’une adresse accessible depuis ce téléphone.
        </p>
        <p v-else>
          Dans l’application, indiquez cette adresse de serveur et votre e-mail de connexion.
        </p>
      </div>
      <div class="address-row">
        <code>{{ origin }}</code>
        <Button
          v-if="!loopback"
          variant="outlined"
          @click="copyOrigin"
        >
          <Copy :size="16" />Copier l’adresse
        </Button>
      </div>
      <small
        v-if="copyNotice"
        role="status"
      >{{ copyNotice }}</small>
    </section>
    <NotebookBackup />
    <AccountDeletion />
  </div>
</template>

<style scoped lang="scss">
.account-overview {
  display: grid;
  gap: var(--space-4);
}

.account-identity {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: var(--space-3) var(--space-5);
  padding: clamp(var(--space-5), 3vw, 2.1rem);
  border-radius: var(--radius-lg);
  background: var(--chrome);
  color: var(--on-chrome-strong);

  .identity-text {
    flex: 1 1 13rem;
    min-width: 0;
  }

  .identity-heading {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    column-gap: var(--space-3);
    margin-bottom: var(--space-1);

    h2 {
      font-size: clamp(1.5rem, 3vw, 2rem);
    }

    small {
      // Centre the badge on the lowercase letters and keep the same gap when it wraps.
      margin-block-start: var(--space-1);
      padding: var(--space-1) var(--space-2);
      border-radius: var(--radius-sm);
      background: var(--chrome-raised);
      color: var(--on-chrome-muted);
      font-size: var(--text-sm);
      font-weight: var(--weight-medium);
      line-height: 1.2;
    }
  }

  p {
    color: var(--on-chrome);
    overflow-wrap: anywhere;
  }
}

.account-emblem {
  display: grid;
  place-items: center;
  width: 3.4rem;
  height: 3.4rem;
  border-radius: var(--radius-lg);
  background: var(--chrome-raised);
  color: var(--on-chrome-accent);
}

.end-session {
  display: inline-flex;
  align-items: center;
  gap: var(--space-2);
  min-height: 42px;
  padding: var(--space-2) var(--space-3);
  background: var(--chrome-raised);
  color: var(--on-chrome-strong);
  border: 1px solid color-mix(in srgb, var(--on-chrome-muted) 30%, transparent);
  border-radius: var(--radius-md);

  &:hover {
    background: color-mix(in srgb, var(--chrome-raised) 80%, var(--on-chrome));
  }
}

.account-cards {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 18rem), 1fr));
  gap: var(--space-4);
}

.account-card {
  min-width: 0;
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: var(--space-4);
  padding: clamp(1.15rem, 2.6vw, 1.75rem);
  background: var(--page);
  border: 1px solid var(--line);
  border-radius: var(--radius-lg);

  :deep(h2) {
    display: flex;
    align-items: center;
    gap: var(--space-3);
    font-size: var(--card-title);
    color: var(--espresso);
  }

  h3 {
    font-size: var(--text-control);
  }

  :deep(p), li {
    color: var(--muted);
    font-size: var(--text-control);
  }

  h3 + p, h2 + p {
    margin-top: var(--space-1);
  }

  .text-button {
    margin-top: auto;
  }
}

.account-perks {
  display: grid;
  gap: var(--space-2);
  margin: 0;
  padding: 0;
  list-style: none;

  li {
    display: flex;
    align-items: flex-start;
    gap: var(--space-2);
  }

  svg {
    flex: none;
    margin-top: var(--space-1);
    color: var(--roast);
  }
}

.preference {
  display: grid;
  gap: var(--space-3);
  width: 100%;

  & + & {
    padding-top: var(--space-4);
    border-top: 1px solid var(--line);
  }
}

.calendar-setting {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr) auto;
  align-items: center;
  gap: var(--space-3);
  padding: var(--space-3);
  border: 1px solid var(--line);
  border-radius: var(--radius-md);
  background: var(--page);
  color: var(--espresso);
  text-align: start;

  &:hover {
    background: var(--panel-tint);
    border-color: var(--control-border);
  }

  strong, small {
    display: block;
  }

  strong {
    font-size: var(--text-control);
  }

  small {
    margin-top: .15rem;
    color: var(--muted);
  }

  .calendar-icon {
    display: grid;
    place-items: center;
    width: 2.25rem;
    height: 2.25rem;
    border-radius: var(--radius-md);
    background: var(--vacation-surface);
    color: var(--vacation-mark);
  }
}

.school-list {
  display: grid;
  gap: var(--space-2);
  margin: calc(-1 * var(--space-2)) 0 0;
  padding-inline-start: var(--space-5);
  overflow-wrap: anywhere;
}

.address-row {
  width: 100%;
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-3) var(--space-4);

  code {
    user-select: all;
    overflow-wrap: anywhere;
    color: var(--espresso);
  }
}
</style>
