<script setup lang="ts">
import { NuxtLink } from '#components'
import { BookOpen, CalendarDays, FileUp, Link2, RefreshCw, Unlink } from '@lucide/vue'
import type { PlannerItem } from '#shared/planner'
import { isJournalBusy } from '~/utils/api-response'
import { errorText } from '~/utils/planner'

defineEmits<{ open: [item: PlannerItem] }>()
const { signIn } = useCarnetLinks()
const { mode, feedConnected, schoolCalendar, connectFeed, refreshFeed, disconnectFeed, importCalendar, acknowledgeError } = useWorkspace()
const feedUrl = ref(''),
  notice = ref(''),
  failed = ref(false),
  active = ref(false)
const picker = ref<HTMLInputElement>()
async function action(fn: () => Promise<string>) {
  notice.value = ''
  failed.value = false
  active.value = true
  try {
    notice.value = await fn()
  }
  catch (err) {
    acknowledgeError(err)
    failed.value = !isJournalBusy(err)
    notice.value = errorText(err)
  }
  finally {
    active.value = false
  }
}
function upload(event: Event) {
  const input = event.target as HTMLInputElement,
    file = input.files?.[0]
  if (file) {
    void action(async () => {
      const count = await importCalendar(file)
      return count + ' événement(s) importé(s) ou actualisé(s).'
    })
  }
  input.value = ''
}
</script>

<template>
  <div class="pronote-settings">
    <JournalConnection
      v-if="mode === 'account'"
      @open="$emit('open', $event)"
    />
    <div
      v-else
      class="connection-card"
    >
      <header class="connection-title">
        <BookOpen
          :size="20"
          aria-hidden="true"
        />
        <h2>Relier mon espace professeur</h2>
      </header>
      <p>Connectez-vous à votre compte Café Latte pour y relier votre établissement.</p>
      <Button
        :to="{ path: signIn, query: { suivant: '/carnet/pronote' } }"
        :as="NuxtLink"
      >
        Se connecter par e-mail
      </Button>
    </div>
    <details class="connection-card">
      <summary>
        <span class="connection-title">
          <CalendarDays
            :size="20"
            aria-hidden="true"
          />
          <h2>Importer un calendrier iCal</h2>
        </span>
      </summary>
      <p>
        Exportez votre emploi du temps au format iCal depuis votre espace professeur, puis importez le fichier
        dans votre agenda.
      </p>
      <input
        ref="picker"
        hidden
        tabindex="-1"
        type="file"
        accept=".ics,text/calendar"
        aria-label="Fichier iCal"
        @change="upload"
      >
      <Button
        variant="outlined"
        :disabled="active"
        @click="picker?.click()"
      >
        <FileUp :size="17" />Importer un fichier .ics
      </Button>
      <div class="connection-sub">
        <h3>Abonnement au calendrier</h3>
        <template v-if="mode === 'account'">
          <p v-if="schoolCalendar">
            Votre emploi du temps est synchronisé avec le compte professeur lié ci-dessus.
          </p>
          <template v-else-if="feedConnected">
            <p>Votre calendrier PRONOTE est abonné. Il s’actualise lorsque le carnet est ouvert.</p>
            <div class="actions">
              <Button
                variant="outlined"
                :disabled="active"
                @click="action(async () => (await refreshFeed()).changed + ' événement(s) actualisé(s).')"
              >
                <RefreshCw :size="15" />Actualiser
              </Button><Button
                variant="link"
                :disabled="active"
                @click="
                  action(async () => {
                    await disconnectFeed()
                    return 'Abonnement retiré.'
                  })
                "
              >
                <Unlink :size="15" />Retirer l’abonnement
              </Button>
            </div>
          </template>
          <form
            v-else
            @submit.prevent="
              action(async () => {
                await connectFeed(feedUrl.trim())
                feedUrl = ''
                return 'Calendrier connecté.'
              })
            "
          >
            <label>Lien iCal fourni par PRONOTE<InputText
              v-model="feedUrl"
              required
              type="url"
              autocomplete="off"
              placeholder="https://…"
            /></label>
            <p class="help">
              Le serveur Café Latte doit autoriser le domaine de votre établissement.
            </p>
            <Button
              type="submit"
              variant="outlined"
              :disabled="active"
            >
              <Link2 :size="16" />S’abonner
            </Button>
          </form>
        </template>
        <p v-else>
          Connectez-vous à un compte Café Latte pour actualiser automatiquement les cours depuis un lien iCal.
        </p>
      </div>
      <ActionFeedback
        :message="notice"
        :failed="failed"
      />
    </details>
  </div>
</template>

<style scoped lang="scss">
.connection-sub {
  border-top: 1px solid var(--line);
  margin-top: var(--space-5);
  padding-top: var(--space-5);

  h3 {
    font-size: var(--text-body);
  }

  form {
    margin-top: var(--space-3);
  }
}

.help {
  font-size: var(--text-sm);
}

details > .notice,
details > .alert {
  margin-block-start: var(--space-4);
}

.pronote-settings {
  display: grid;
  gap: var(--space-4);
}

summary {
  cursor: pointer;

  .connection-title {
    display: inline-flex;
    margin: 0;
    vertical-align: middle;
  }
}
</style>
