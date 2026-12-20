<script setup lang="ts">
import { CalendarPlus, CalendarSync, Copy, ExternalLink, Link2Off } from '@lucide/vue'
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
      <p>Suivez votre agenda dans un autre calendrier. La fréquence des mises à jour et les rappels dépendent de votre application.</p>
      <p>Gardez le lien privé. Il donne accès aux titres, classes, lieux et horaires des événements sélectionnés.</p>
    </AccountActionRow>
    <template v-if="settings">
      <fieldset :disabled="pending">
        <legend class="field-label">
          Événements à inclure
        </legend>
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
      </fieldset>
      <p v-if="!selection.length">
        Cochez au moins une catégorie pour enregistrer votre sélection.
      </p>
      <div
        v-if="link && !changed"
        class="calendar-services"
        role="group"
        aria-labelledby="calendar-services-label"
      >
        <span
          id="calendar-services-label"
          class="field-label"
        >S’abonner avec</span>
        <div class="actions">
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
        </div>
      </div>
      <div class="actions">
        <Button
          v-if="!link || changed"
          :disabled="pending || !selection.length"
          @click="request('PUT')"
        >
          {{ link ? 'Enregistrer la sélection' : 'Créer un lien privé' }}
        </Button>
        <Button
          v-if="link"
          variant="outlined"
          :disabled="pending || changed"
          @click="copyLink"
        >
          <Copy :size="16" />Copier le lien privé
        </Button>
        <Button
          v-if="link"
          severity="danger"
          variant="text"
          :disabled="pending"
          @click="request('DELETE')"
        >
          <Link2Off :size="16" />Révoquer le lien
        </Button>
      </div>
      <p v-if="link">
        Pour Google Agenda, utilisez de préférence un ordinateur : l’abonnement apparaîtra aussi sur votre téléphone. Si rien ne s’ouvre, copiez le lien et ajoutez un abonnement par URL dans votre calendrier.
      </p>
      <p v-if="link">
        Google et Outlook reçoivent le lien privé et peuvent mettre plusieurs heures à afficher un changement. Modifiez vos événements dans Café Latte.
      </p>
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
  fieldset {
    min-width: 0;
    margin: 0;
    padding: 0;
    border: 0;
  }

  .calendar-options {
    display: flex;
    flex-wrap: wrap;
    gap: var(--space-1) var(--space-5);
  }

  .check-label {
    padding-block: var(--space-2);
    cursor: pointer;
  }

  .calendar-services {
    display: grid;
    gap: var(--space-2);
    width: 100%;
  }

  > label {
    width: 100%;
  }

  @container (width < 32rem) {
    .actions {
      display: grid;
      width: 100%;
    }
  }
}
</style>
