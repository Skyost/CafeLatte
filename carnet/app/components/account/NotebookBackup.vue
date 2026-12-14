<script setup lang="ts">
import { Archive, Download, Upload } from '@lucide/vue'
import type { NotebookArchive } from '#shared/notebook-archive'
import { readArchive } from '~/utils/notebook-archive'
import { saveBlob } from '~/utils/lesson-files'
import { dateKey, errorText } from '~/utils/planner'

const { exportNotebook, restoreNotebook, mode, email, acknowledgeError } = useWorkspace()
const chooser = ref<HTMLInputElement>(), pending = shallowRef<NotebookArchive>()
const progress = ref(''), notice = ref(''), failed = ref(false)
watch([mode, email], () => {
  pending.value = undefined
})
async function run(label: string, work: () => Promise<void>) {
  if (progress.value) {
    return
  }
  progress.value = label
  notice.value = ''
  failed.value = false
  try {
    await work()
  }
  catch (error) {
    acknowledgeError(error)
    failed.value = true
    notice.value = errorText(error)
  }
  finally { progress.value = '' }
}
function download() {
  return run('Préparation de la sauvegarde…', async () => {
    const blob = await exportNotebook()
    saveBlob(blob, 'cafe-latte-' + dateKey(new Date()) + '.json')
    notice.value = 'Sauvegarde prête à télécharger.'
  })
}
function selectFile(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  input.value = ''
  if (!file) {
    return
  }
  pending.value = undefined
  const owner = email.value, source = mode.value
  return run('Vérification du fichier…', async () => {
    const archive = await readArchive(file)
    if (owner === email.value && source === mode.value) {
      pending.value = archive
    }
  })
}
function restore() {
  const archive = pending.value
  if (!archive) {
    return
  }
  return run('Restauration en cours…', async () => {
    const { restored, erased } = await restoreNotebook(archive)
    pending.value = undefined
    notice.value = 'Fiches restaurées : ' + restored + '. Déjà présentes : ' + (archive.items.length - restored - erased) + '.'
      + (erased ? ' Non restaurées car effacées à la fin de l’année scolaire : ' + erased + '.' : '')
  })
}
</script>

<template>
  <section
    id="sauvegarde"
    class="account-card backup"
  >
    <AccountActionRow>
      <h2><Archive :size="20" />Sauvegarde du carnet</h2>
      <p>Emportez vos fiches, écrans de classe, liens et fichiers joints dans un fichier que vous pourrez restaurer sur un autre appareil. Les documents hébergés uniquement par PRONOTE restent accessibles via l’établissement relié.</p>
      <input
        ref="chooser"
        type="file"
        accept=".json,application/json"
        hidden
        @change="selectFile"
      >
      <div
        v-if="pending"
        class="backup-preview"
      >
        <strong>{{ pending.items.length }} fiche{{ pending.items.length > 1 ? 's' : '' }} · {{ Object.keys(pending.files).length }} fichier{{ Object.keys(pending.files).length > 1 ? 's' : '' }}</strong>
        <p>Les fiches manquantes ou supprimées seront restaurées, sauf celles effacées par le nettoyage annuel de ce carnet. Les fiches présentes garderont leur contenu actuel.</p>
      </div>
      <template #actions>
        <template v-if="pending">
          <Button
            type="button"
            :disabled="!!progress"
            @click="restore"
          >
            Restaurer dans ce carnet
          </Button>
          <Button
            type="button"
            variant="outlined"
            :disabled="!!progress"
            @click="pending = undefined"
          >
            Annuler
          </Button>
        </template>
        <template v-else>
          <Button
            type="button"
            variant="outlined"
            :disabled="!!progress"
            @click="download"
          >
            <Download :size="16" />Sauvegarder
          </Button>
          <Button
            type="button"
            variant="outlined"
            :disabled="!!progress"
            @click="chooser?.click()"
          >
            <Upload :size="16" />Choisir une sauvegarde
          </Button>
        </template>
      </template>
    </AccountActionRow>
    <ActionFeedback
      :progress="progress"
      :message="notice"
      :failed="failed"
      success
    />
  </section>
</template>

<style scoped lang="scss">
.backup-preview {
  display: grid;
  gap: var(--space-3);
}
</style>
