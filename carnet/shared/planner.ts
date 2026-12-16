import { type BoardLayout, timerSeconds, validDay, validFrame, widgetTypes } from './board-layout.ts'
import { type JournalBlock, validBlock } from './journal-blocks.ts'
import {
  type LessonCategory,
  validCategoryBlocks,
  validCategoryName,
  validCategoryOptions
} from './lesson-categories.ts'
import { type LessonAttachment, type TextOp, validAttachments, validDocument, webUrl } from './lesson-document.ts'
import { type Assignment, validAssignments } from './assignments.ts'

/** Item kinds understood by both API validation and the notebook. */
const kinds = ['lesson', 'meeting', 'council', 'task', 'note', 'board', 'link', 'lessonVisibility', 'course', 'courseLevel', 'courseChapter', 'courseClass'] as const
/** Editable payload shared by the web client, mobile client and synchronization API. */
export interface ItemData {
  /** Selects the editor, calendar behavior and validation rules. */
  kind: (typeof kinds)[number]
  /** Display title of the agenda entry or notebook item. */
  title: string
  /** Reusable course linked to a calendar occurrence. */
  courseId?: string
  /** Level shared by courses, chapters and class assignments. */
  levelId?: string
  /** Optional chapter within the course's level. */
  chapterId?: string
  /** Destination of a saved link. */
  url?: string
  /** Start of a scheduled item as an ISO timestamp with an explicit offset. */
  start?: string
  /** Optional end timestamp, including its offset. */
  end?: string
  /** Class or group label displayed in agenda filters. */
  group?: string
  /** Room or meeting place. */
  location?: string
  /** Last permission reported for this lesson by the provider. */
  journalAccess?: 'editable' | 'unavailable' | 'locked'
  /** A changed calendar export needs a detailed read of the native content blocks. */
  journalRefreshNeeded?: boolean
  /** The teacher service has supplied a comparison baseline for this occurrence. */
  nativeJournalRead?: boolean
  /** A full read confirmed there is no journal row. A new entry still requires a fresh slot check. */
  nativeJournalBlank?: boolean
  /** Content types last read for individual PRONOTE blocks. */
  lessonCategories?: LessonCategory[]
  /** Types available for selection at the linked school. */
  categoryOptions?: string[]
  /** Locally proposed type names keyed by block, or by “single” before identification. */
  categoryDrafts?: Record<string, string>
  /** Requested type of a new primary content block. */
  plannedCategory?: string
  /** Provider identity of the first content block, when known. */
  contentId?: string
  /** Ordered blocks following the primary lesson content. */
  additionalContents?: JournalBlock[]
  /** Title of the first content block, separate from the timetable title. */
  lessonTitle?: string
  /** Formatted text operations for the primary block. */
  contentOps?: TextOp[]
  /** Links and files belonging to the primary block. */
  attachments?: LessonAttachment[]
  /** Explicit visibility date (YYYY-MM-DD), mutually exclusive with publicationMode. */
  publicationDate?: string
  /** Explicit override. When absent, keep PRONOTE's current setting, automatic for a new journal. */
  publicationMode?: 'automatic' | 'immediate'
  /** Visibility date last read in PRONOTE, as YYYY-MM-DD. Maintained by the server. */
  journalPublication?: string
  /** Visibility flag stored separately from the synchronization tombstone. */
  hidden?: boolean
  /** Calendar-managed visibility while PRONOTE omits an unchanged occurrence. Independent of manual hiding. */
  hiddenByAbsence?: boolean
  /** School scope of a visibility rule or a lesson detached from PRONOTE by a backup. */
  visibilitySchool?: string
  /** Plain-text representation of the primary block or the note body. */
  content?: string
  /** Structured homework with optional due dates and attachments. */
  assignments?: Assignment[]
  /** Identifier associating the entry with a connected school calendar. */
  schoolId?: string
  /** Teacher portal associated with this lesson. */
  schoolPortal?: string
  /** Plain-text projection of the homework for clients using a single text field. */
  homework?: string
  /** Preparation checklist and per-task completion state. */
  todos?: {
    id: string
    text: string
    done: boolean
  }[]
  /** Completion flag for an individual task. */
  done?: boolean
  /** Lead time before the start, in minutes. Null disables the reminder. */
  reminderMinutes?: number | null
  /** Saved classroom screen layout including column count, widgets and background. */
  layout?: BoardLayout
  /** Occurrence identity from the imported timetable. */
  sourceId?: string
  /** Documents supplied by the calendar outside its journal description. */
  sourceAttachments?: LessonAttachment[]
  /** Whether the provider currently lists, cancels or omits this occurrence. */
  sourceStatus?: string
  /** Timetable notice displayed by the school, independently of cancellation. */
  sourceStatusLabel?: string
  /**
   * Additional synchronization and provider metadata. The archive exporter selects explicitly
   * portable fields.
   */
  [key: string]: unknown
}
/** Account-scoped item envelope used for optimistic writes and incremental synchronization. */
export interface PlannerItem {
  /** Display-only result of matching the notebook's current visibility rules. */
  hiddenByRule?: boolean
  /** Stable identifier retained across edits and calendar refreshes. */
  id: string
  /** Server revision expected as the base of the next write. */
  revision: number
  /** Tombstone that propagates a deletion to other devices. */
  deleted: boolean
  /** Editable notebook fields for this revision. */
  data: ItemData
}
/**
 * Older paired journals predate the school and feed markers.
 * Standalone iCal files have a source snapshot but no connected timetable.
 */
export function hasPronoteTimetable(data: Partial<ItemData>) {
  return data.fromFeed === true || Boolean(data.schoolId || data.teacherSubject || (data.sourceId && !data.sourceSnapshot))
}

/** Schedule fields that participate in a three-way merge when refreshing a feed. */
export const timetableFields = ['title', 'start', 'end', 'group', 'location'] as const

/** Display the lesson subject without repeating the class shown beside it in the timetable. */
export function timetableTitle({ kind, title, group }: Pick<ItemData, 'kind' | 'title' | 'group'>) {
  if (kind !== 'lesson' || !group?.trim()) {
    return title
  }
  const suffix = ' - ' + group.trim()
  const label = title.trimEnd()
  return label.endsWith(suffix) ? label.slice(0, -suffix.length).trimEnd() || title : title
}

/** Show the latest calendar observation, including the school's wording when supplied. */
export function timetableNotice(data: Partial<ItemData>) {
  if (data.sourceStatus === 'absent') {
    return 'À vérifier'
  }
  return data.sourceStatusLabel || (data.sourceStatus === 'cancelled' ? 'Cours annulé' : '')
}

/** Return a user-facing validation error or undefined if the item may be stored. */
export function validateItem(value: unknown): string | undefined {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    return 'Fiche invalide.'
  }
  const d = value as ItemData
  if (!kinds.includes(d.kind)) {
    return 'Type de fiche inconnu.'
  }
  for (const id of [d.courseId, d.levelId, d.chapterId]) {
    if (id !== undefined && (typeof id !== 'string' || !/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(id))) {
      return 'Référence de classement invalide.'
    }
  }
  if (['courseChapter', 'courseClass'].includes(d.kind) && !d.levelId) {
    return 'Choisissez un niveau.'
  }
  if (d.sourceStatusLabel !== undefined && (typeof d.sourceStatusLabel !== 'string' || d.sourceStatusLabel.length > 200)) {
    return 'Libellé de séance invalide.'
  }
  if (typeof d.title !== 'string' || !d.title.trim() || d.title.length > 300) {
    return 'Le titre doit contenir entre 1 et 300 caractères.'
  }
  for (const k of ['group', 'location', 'content', 'homework', 'sourceId']) {
    if (d[k] != null && (typeof d[k] !== 'string' || (d[k] as string).length > 32000)) {
      return 'Champ texte invalide.'
    }
  }
  if (d.kind === 'link' && !webUrl(d.url)) {
    return 'Indiquez une adresse HTTP ou HTTPS sans identifiants.'
  }
  if (d.journalAccess !== undefined && !['editable', 'unavailable', 'locked'].includes(d.journalAccess)) {
    return 'Accès au cahier invalide.'
  }
  if (d.lessonCategories !== undefined && !validCategoryBlocks(d.lessonCategories)) {
    return 'Types de contenu invalides.'
  }
  if (d.categoryOptions !== undefined && !validCategoryOptions(d.categoryOptions)) {
    return 'Liste des types invalide.'
  }
  if (d.categoryDrafts !== undefined && (!d.categoryDrafts || typeof d.categoryDrafts !== 'object'
    || Array.isArray(d.categoryDrafts) || Object.keys(d.categoryDrafts).length > 100
    || !Object.entries(d.categoryDrafts).every(([k, v]) => /^(?:[a-f0-9]{1,8}|single)$/.test(k) && validCategoryName(v)))) {
    return 'Type de contenu préparé invalide.'
  }
  if (d.contentId !== undefined && (typeof d.contentId !== 'string' || d.contentId.length > 300)) {
    return 'Identifiant de contenu invalide.'
  }
  if (d.additionalContents !== undefined && (!Array.isArray(d.additionalContents) || d.additionalContents.length > 99 || !d.additionalContents.every(validBlock))) {
    return 'Contenu de séance invalide.'
  }
  if (d.lessonTitle !== undefined && (typeof d.lessonTitle !== 'string' || d.lessonTitle.length > 1000)) {
    return 'Titre de séance invalide.'
  }
  if (d.plannedCategory !== undefined && !validCategoryName(d.plannedCategory)) {
    return 'Type de contenu invalide.'
  }
  if (d.contentOps !== undefined && !validDocument(d.contentOps)) {
    return 'Mise en forme invalide.'
  }
  if (d.attachments !== undefined && !validAttachments(d.attachments)) {
    return 'Pièces jointes invalides.'
  }
  if (d.hidden !== undefined && typeof d.hidden !== 'boolean') {
    return 'Visibilité invalide.'
  }
  if (d.publicationMode !== undefined && (d.publicationDate !== undefined
    || (d.publicationMode !== 'automatic' && d.publicationMode !== 'immediate'))) {
    return 'Mode de publication invalide.'
  }
  for (const k of ['publicationDate', 'journalPublication'] as const) {
    if (d[k] !== undefined && (typeof d[k] !== 'string' || !validDay(d[k]))) {
      return 'Date de publication invalide.'
    }
  }
  if ((d.visibilitySchool !== undefined || d.kind === 'lessonVisibility')
    && (typeof d.visibilitySchool !== 'string' || d.visibilitySchool.length > 2048)) {
    return 'Établissement de la règle de masquage invalide.'
  }
  if (d.assignments !== undefined && !validAssignments(d.assignments)) {
    return 'Liste des devoirs invalide.'
  }
  if (d.kind === 'course' && [d, ...(d.additionalContents ?? []), ...(d.assignments ?? [])].some(part =>
    part.attachments?.some(file => file.providerName || file.libraryId))) {
    return 'Copiez les documents PRONOTE dans le carnet avant de conserver cette fiche de séance.'
  }
  for (const k of ['start', 'end'] as const) {
    if (
      d[k] != null
      && (typeof d[k] !== 'string'
        || !/^\d{4}-\d\d-\d\dT.*(?:Z|[+-]\d\d:\d\d)$/.test(d[k]!)
        || !Number.isFinite(Date.parse(d[k]!)))
    ) {
      return 'Date invalide.'
    }
  }
  if (['lesson', 'meeting', 'council'].includes(d.kind) && !d.start) {
    return 'Indiquez la date et l’heure.'
  }
  if (d.end && (!d.start || Date.parse(d.end) < Date.parse(d.start))) {
    return 'La fin précède le début.'
  }
  if (
    d.reminderMinutes != null
    && (!Number.isInteger(d.reminderMinutes) || d.reminderMinutes < 0 || d.reminderMinutes > 43200)
  ) {
    return 'Délai de rappel invalide.'
  }
  if (d.done != null && typeof d.done !== 'boolean') {
    return 'État invalide.'
  }
  if (
    d.todos != null
    && (!Array.isArray(d.todos)
      || d.todos.length > 300
      || !d.todos.every(
        t => t && typeof t.id === 'string' && typeof t.text === 'string' && typeof t.done === 'boolean'
      ))
  ) {
    return 'Liste de tâches invalide.'
  }
  if (d.kind === 'board') {
    const board = d.layout
    if (
      !board
      || ![1, 2, 3].includes(board.columns)
      || !Array.isArray(board.widgets)
      || board.widgets.length > 64
    ) {
      return 'Disposition d’écran invalide.'
    }
    if (board.mode !== undefined && !['grid', 'free'].includes(board.mode)) {
      return 'Mode de placement inconnu.'
    }
    if (board.background !== undefined && !['chalk', 'slate', 'bing', 'nasa', 'met', 'cleveland'].includes(board.background)) {
      return 'Fond d’écran inconnu.'
    }
    if (board.backgroundFit !== undefined && !['cover', 'contain'].includes(board.backgroundFit)) {
      return 'Ajustement du fond inconnu.'
    }
    if (board.cardOpacity !== undefined && (!Number.isInteger(board.cardOpacity) || board.cardOpacity < 40 || board.cardOpacity > 100)) {
      return 'Opacité des cartes invalide.'
    }
    if (board.showModuleTitles !== undefined && typeof board.showModuleTitles !== 'boolean') {
      return 'Affichage des titres de modules invalide.'
    }
    if (board.snap !== undefined && typeof board.snap !== 'boolean') {
      return 'Réglage du magnétisme invalide.'
    }
    const ids = new Set<string>()
    for (const w of board.widgets) {
      if (
        !w
        || typeof w.id !== 'string'
        || !w.id
        || ids.has(w.id)
        || !widgetTypes.includes(w.type)
      ) {
        return 'Module d’écran invalide.'
      }
      if (w.text != null && (typeof w.text !== 'string' || w.text.length > 3000)) {
        return 'Le texte du module dépasse 3 000 caractères.'
      }
      if (w.voice !== undefined && !['silent', 'whisper', 'discussion'].includes(w.voice)) {
        return 'Niveau de voix inconnu.'
      }
      if (w.showSeconds !== undefined && typeof w.showSeconds !== 'boolean') {
        return 'Affichage des secondes invalide.'
      }
      if (w.drawn !== undefined && (
        !Array.isArray(w.drawn)
        || w.drawn.length > 1500
        || !w.drawn.every(label => typeof label === 'string')
        || w.drawn.join('\n').length > 3000
      )) {
        return 'Tirage au sort invalide.'
      }
      if (w.url !== undefined && (!webUrl(w.url) || w.url.length > 2000)) {
        return 'Adresse du QR code invalide.'
      }
      if (w.date !== undefined && !validDay(w.date)) {
        return 'Date du compte à rebours invalide.'
      }
      if ((w.groupBy !== undefined && !['count', 'size'].includes(w.groupBy))
        || (w.groupValue !== undefined && (!Number.isInteger(w.groupValue) || w.groupValue < 2 || w.groupValue > 30))
        || (w.groups !== undefined && (
          !Array.isArray(w.groups)
          || w.groups.length > 100
          || !w.groups.every(group => Array.isArray(group) && group.every(name => typeof name === 'string'))
          || w.groups.flat().join('\n').length > 3000
        ))) {
        return 'Groupes invalides.'
      }
      if (w.step !== undefined && (!Number.isInteger(w.step) || w.step < 0 || w.step > 300)) {
        return 'Étape invalide.'
      }
      if ((w.minutes != null && (!Number.isInteger(w.minutes) || w.minutes < 0 || w.minutes > 240))
        || (w.seconds !== undefined && (!Number.isInteger(w.seconds) || w.seconds < 0 || w.seconds > 59))
        || timerSeconds(w) < 1 || timerSeconds(w) > 14_400) {
        return 'Choisissez une durée entre 1 seconde et 4 heures, avec 0 à 59 secondes.'
      }
      if ((w.span !== undefined && ![1, 2, 3].includes(w.span))
        || (w.newRow !== undefined && typeof w.newRow !== 'boolean')
        || (w.frame !== undefined && !validFrame(w.frame))) {
        return 'Placement du module invalide.'
      }
      ids.add(w.id)
    }
  }
  if (JSON.stringify(d).length > 65000) {
    return 'Cette fiche est trop volumineuse.'
  }
}
