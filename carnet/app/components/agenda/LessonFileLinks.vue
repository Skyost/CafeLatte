<script setup lang="ts">
import { Download, ExternalLink, FileText, Link2 } from '@lucide/vue'
import { webUrl, type LessonAttachment } from '#shared/lesson-document'
import { isJournalBusy } from '~/utils/api-response'
import { openDocumentTab } from '~/utils/document-tab'
import { downloadLessonFile, readPronoteDocument } from '~/utils/lesson-files'
import { errorText } from '~/utils/planner'

const props = defineProps<{ files: LessonAttachment[], itemId?: string }>()
const { mode, accountRequest } = useWorkspace()
const busy = ref(false), error = shallowRef<unknown>()
const portal = computed(() => teacherReconnectPortal(error.value))

async function openFile(file: LessonAttachment) {
  busy.value = true
  error.value = undefined
  try {
    if (file.fileId) {
      await downloadLessonFile(file, mode.value === 'local', accountRequest)
    }
    else {
      await openDocumentTab(file.label, () => readPronoteDocument(file, props.itemId, accountRequest))
    }
  }
  catch (issue) { error.value = issue }
  finally { busy.value = false }
}
</script>

<template>
  <div class="compact-files">
    <ul>
      <li
        v-for="(file, index) in files"
        :key="index"
      >
        <a
          v-if="webUrl(file.url)"
          :href="file.url"
          target="_blank"
          rel="noopener noreferrer"
        ><Link2 :size="15" /><span>{{ file.label }}</span><ExternalLink :size="13" /></a>
        <button
          v-else-if="file.fileId || (file.providerName && itemId && mode === 'account')"
          type="button"
          :disabled="busy"
          :aria-label="(file.fileId ? 'Télécharger ' : 'Ouvrir ') + file.label"
          @click="openFile(file)"
        >
          <FileText :size="15" /><span>{{ file.label }}</span>
          <component
            :is="file.fileId ? Download : ExternalLink"
            :size="13"
          />
        </button>
        <span v-else><FileText :size="15" />{{ file.label }}</span>
      </li>
    </ul>
    <ActionFeedback
      :message="error ? errorText(error) : ''"
      :failed="!isJournalBusy(error)"
    >
      <TeacherReconnect
        v-if="portal"
        :portal="portal"
      />
    </ActionFeedback>
  </div>
</template>

<style scoped lang="scss">
.compact-files {
  ul {
    display: grid;
    gap: var(--space-1);
    margin: 0;
    padding: 0;
    list-style: none;
  }

  li > * {
    display: flex;
    align-items: center;
    gap: var(--space-2);
    width: 100%;
    padding: var(--space-2);
    border-radius: var(--radius-sm);
    background: var(--panel-tint);
    font-size: var(--text-sm);
    text-align: start;
    overflow-wrap: anywhere;
  }

  li > :is(a, button):hover {
    background: var(--foam);
  }

  svg {
    flex: none;
    color: var(--muted);
  }

  span + svg {
    margin-inline-start: auto;
  }
}
</style>
