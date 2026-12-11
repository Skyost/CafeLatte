import { validateItem, type ItemData, type PlannerItem } from './planner.ts'
import { visibilitySchool } from './lesson-visibility.ts'

/** Version one contains portable notebook fields and content-addressed files only. */
const fields = [
  'courseId', 'levelId', 'chapterId', 'kind', 'title', 'url', 'start', 'end', 'group', 'location', 'lessonTitle', 'content',
  'contentOps', 'attachments', 'additionalContents', 'assignments', 'homework', 'todos',
  'done', 'hidden', 'visibilitySchool', 'reminderMinutes', 'layout', 'lessonCategories', 'categoryOptions',
  'categoryDrafts', 'plannedCategory', 'sourceStatus', 'sourceStatusLabel'
] as const
const uuid = /^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i
/** Wire format used by both clients. File keys are SHA-256 hex digests. */
export interface NotebookArchive {
  /** Archive discriminator checked before parsing imported notebook records. */
  format: 'cafe-latte'
  /** Wire-format version shared by the browser and the mobile companion. */
  version: 1
  /** Notebook IDs and portable data. Destination revisions are assigned during restoration. */
  items: Pick<PlannerItem, 'id' | 'data'>[]
  /** Base64 file contents indexed by the SHA-256 digest referenced by attachments. */
  files: Record<string, string>
}
/** Copy the notebook content independently of its account and provider configuration. */
export function portable(data: ItemData): ItemData {
  const copy = Object.fromEntries(fields.filter(key => data[key] != null).map(key => [key, data[key]])) as ItemData
  if (data.kind === 'lesson' && visibilitySchool(data)) {
    copy.visibilitySchool = visibilitySchool(data)
  }
  return copy
}
/** Collect each stored file once, including additional contents and homework. */
export function archiveFiles(items: NotebookArchive['items']) {
  return new Set(items.flatMap(({ data }) =>
    [data, ...(data.additionalContents ?? []), ...(data.assignments ?? [])]
      .flatMap(part => part.attachments?.flatMap(a => a.fileId ? [a.fileId] : []) ?? [])))
}
/**
 * Validate unique IDs and field shapes before a restore or library import.
 * Each row’s data is replaced in place by its portable subset. File-byte
 * integrity is checked separately by the archive reader.
 * @throws On the first invalid record, duplicate ID or invalid notebook field.
 */
export function validateArchiveItems(items: NotebookArchive['items']) {
  const ids = new Set<string>()
  for (const row of items) {
    if (!row || typeof row.id !== 'string' || !uuid.test(row.id) || ids.has(row.id) || !row.data) {
      throw Error('La sauvegarde contient une fiche sans identifiant valide ou en double.')
    }
    row.data = portable(row.data)
    if (row.data.sourceStatus !== undefined && typeof row.data.sourceStatus !== 'string') {
      throw Error('Statut de séance invalide.')
    }
    const error = validateItem(row.data)
    if (error) {
      throw Error('Fiche invalide dans la sauvegarde. ' + error)
    }
    ids.add(row.id)
  }
}
