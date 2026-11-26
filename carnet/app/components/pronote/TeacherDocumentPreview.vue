<script setup lang="ts">
import { Download, ExternalLink } from '@lucide/vue'

const props = defineProps<{ file: File }>()
const url = ref('')
const image = computed(() => props.file.type.startsWith('image/'))
const pdf = computed(() => props.file.type === 'application/pdf')
const pdfViewer = navigator.pdfViewerEnabled !== false

// Keep the bytes available to the viewer and download link for as long as the document is open.
watch(() => props.file, (file, _, onCleanup) => {
  const objectUrl = URL.createObjectURL(file)
  url.value = objectUrl
  onCleanup(() => URL.revokeObjectURL(objectUrl))
}, { immediate: true })
</script>

<template>
  <div class="document-preview">
    <img
      v-if="image"
      :src="url"
      :alt="file.name"
    >
    <iframe
      v-else-if="pdf && pdfViewer"
      :src="url"
      :title="file.name"
    />
    <p v-else>
      {{ pdf ? 'Le lecteur PDF de ce navigateur est désactivé ou indisponible.' : 'Ce format de fichier ne dispose pas d’un aperçu.' }}
    </p>
    <div class="preview-actions">
      <a
        v-if="image || (pdf && pdfViewer)"
        class="text-button"
        :href="url"
        target="_blank"
        rel="noopener noreferrer"
      ><ExternalLink :size="15" />Ouvrir dans un onglet</a>
      <a
        class="text-button"
        :href="url"
        :download="file.name"
      ><Download :size="15" />Télécharger</a>
    </div>
  </div>
</template>

<style scoped lang="scss">
.document-preview {
  display: grid;
  gap: .5rem;
  min-width: 0;

  img, iframe {
    width: 100%;
    border: 1px solid var(--line);
    border-radius: .5rem;
  }

  iframe { height: min(65dvh, 42rem); }
  img { max-height: 65dvh; object-fit: contain; }
  p { margin: 0; }
}

.preview-actions {
  display: flex;
  flex-wrap: wrap;
  gap: .5rem 1rem;
}
</style>
