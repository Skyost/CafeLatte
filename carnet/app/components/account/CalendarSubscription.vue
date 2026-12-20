<script setup lang="ts">
import { CalendarPlus, CalendarSync, Copy, ExternalLink, Link2, Link2Off, Save } from '@lucide/vue'
import { calendarKinds, calendarSubscriptionLinks, type CalendarKind, type CalendarSettings } from '#shared/calendar-export'
import { errorText } from '~/utils/planner'

const { accountRequest } = useWorkspace()
const { ask } = useAsk()
const labels = { lesson: 'Cours', meeting: 'Événements', council: 'Conseils', task: 'Tâches datées' }
const settings = ref<CalendarSettings>()
const selection = ref<CalendarKind[]>([])
const pending = ref(false)
const failure = ref('')
const notice = ref('')
const showLink = ref(false)
const link = computed(() => settings.value?.path ? new URL(settings.value.path, window.location.origin).href : '')
const subscribe = computed(() => calendarSubscriptionLinks(link.value))
const changed = computed(() => calendarKinds.some(kind => settings.value?.kinds.includes(kind) !== selection.value.includes(kind)))

async function request(method: 'GET' | 'PUT' | 'DELETE') {
  if (pending.value) {
    return
  }
  const id = settings.value?.id ?? null
  if (method === 'DELETE' && !await ask({
    title: 'Révoquer le lien du calendrier ?',
    message: 'Tous les calendriers qui utilisent ce lien cesseront de recevoir vos événements. Les copies déjà téléchargées peuvent rester sur vos appareils.',
    confirm: 'Révoquer le lien', danger: true, focusCancel: true
  })) {
    return
  }
  pending.value = true
  notice.value = ''
  failure.value = ''
  try {
    const body = method === 'PUT' ? { id, kinds: selection.value } : { id }
    const result = await accountRequest<CalendarSettings>('calendar', method, body)
    settings.value = result
    selection.value = result.id ? [...result.kinds] : ['lesson']
    showLink.value = false
    if (method === 'PUT') {
      notice.value = id ? 'Sélection enregistrée. Le lien reste le même.' : 'Lien privé créé.'
    }
    else if (method === 'DELETE') {
      notice.value = 'Lien révoqué.'
    }
  }
  catch (error) {
    failure.value = errorText(error)
  }
  finally {
    pending.value = false
  }
}
async function copyLink() {
  notice.value = ''
  try {
    await navigator.clipboard.writeText(link.value)
    notice.value = 'Lien privé copié.'
  }
  catch {
    showLink.value = true
    notice.value = 'Sélectionnez le lien pour le copier.'
  }
}
onMounted(() => request('GET'))
</script>

<template>
  <section class="account-card calendar-subscription">
    <AccountActionRow>
      <h2><CalendarSync :size="20" />Abonnement au calendrier</h2>
      <p>Suivez votre agenda dans un autre calendrier. Celui-ci gère les rappels et les mises à jour.</p>
      <p>Gardez le lien privé. Il donne accès aux titres, classes, lieux et horaires des événements sélectionnés.</p>
      <fieldset
        v-if="settings"
        :disabled="pending"
      >
        <legend>Événements à inclure</legend>
        <div class="calendar-options">
          <label
            v-for="kind in calendarKinds"
            :key="kind"
            class="check-label"
          >
            <Checkbox
              v-model="selection"
              :value="kind"
              :disabled="pending"
            />{{ labels[kind] }}
          </label>
        </div>
        <p
          v-if="!selection.length"
          role="status"
        >
          Cochez au moins une catégorie pour enregistrer votre sélection.
        </p>
      </fieldset>
      <template
        v-if="settings && (!link || changed)"
        #actions
      >
        <Button
          variant="outlined"
          :disabled="pending || !selection.length"
          @click="request('PUT')"
        >
          <component
            :is="link ? Save : Link2"
            :size="16"
          />
          {{ link ? 'Enregistrer la sélection' : 'Créer un lien privé' }}
        </Button>
      </template>
    </AccountActionRow>
    <template v-if="link">
      <AccountActionRow
        v-if="!changed"
        class="calendar-services"
      >
        <h3>S’abonner depuis une application</h3>
        <p>Google et Outlook reçoivent le lien privé et peuvent mettre plusieurs heures à afficher un changement. Pour Google Agenda, privilégiez un ordinateur.</p>
        <template #actions>
          <Button
            as="a"
            variant="outlined"
            :href="subscribe.google"
            target="_blank"
            rel="noopener noreferrer"
          >
            <ExternalLink :size="16" />Google Agenda
          </Button>
          <Button
            as="a"
            variant="outlined"
            :href="subscribe.outlook"
            target="_blank"
            rel="noopener noreferrer"
          >
            <ExternalLink :size="16" />Outlook.com
          </Button>
          <Button
            as="a"
            variant="outlined"
            :href="subscribe.app"
          >
            <CalendarPlus :size="16" />Apple et autres
          </Button>
        </template>
      </AccountActionRow>
      <AccountActionRow>
        <h3>Lien privé</h3>
        <p v-if="changed">
          Enregistrez votre sélection pour utiliser le lien avec les nouvelles catégories.
        </p>
        <p v-else>
          Si votre calendrier ne s’ouvre pas, copiez le lien et ajoutez un abonnement par URL.
        </p>
        <template #actions>
          <Button
            variant="outlined"
            :disabled="pending || changed"
            @click="copyLink"
          >
            <Copy :size="16" />Copier le lien privé
          </Button>
          <Button
            severity="danger"
            variant="outlined"
            :disabled="pending"
            @click="request('DELETE')"
          >
            <Link2Off :size="16" />Révoquer le lien
          </Button>
        </template>
      </AccountActionRow>
      <label v-if="showLink && !changed">Lien privé
        <InputText
          :model-value="link"
          readonly
          @focus="($event.target as HTMLInputElement).select()"
        />
      </label>
    </template>
    <ActionFeedback
      :message="failure || notice"
      :failed="!!failure"
      :progress="pending ? 'Mise à jour du calendrier…' : ''"
    >
      <Button
        v-if="failure"
        variant="link"
        @click="request('GET')"
      >
        Recharger les réglages
      </Button>
    </ActionFeedback>
  </section>
</template>

<style scoped lang="scss">
.calendar-subscription {
  .account-action-row + .account-action-row {
    padding-top: var(--space-4);
    border-top: 1px solid var(--line);
  }

  // Keep the three app buttons together without squeezing the instructions.
  @container (50rem <= width < 60rem) {
    .calendar-services {
      grid-template-columns: minmax(0, 1fr);

      :deep(.actions) {
        justify-content: flex-start;
      }
    }
  }

  h3,
  legend {
    font-size: var(--text-control);
    font-weight: var(--weight-semibold);
  }

  fieldset {
    min-width: 0;
    margin: var(--space-2) 0 0;
    padding: 0;
    border: 0;
  }

  legend {
    padding: 0;
  }

  .calendar-options {
    display: flex;
    flex-wrap: wrap;
    gap: 0 var(--space-5);
  }

  .check-label {
    padding-block: var(--space-2);
    cursor: pointer;
  }

  > label {
    width: 100%;
  }
}
</style>
