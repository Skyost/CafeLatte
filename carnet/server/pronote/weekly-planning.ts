import type { TimetableClassLesson } from '@blockshub/pawnote-lts'

type TimetableLesson = Pick<TimetableClassLesson, 'id' | 'groupNames' | 'subject'>

/** Match the subject and class of a calendar export against PRONOTE's timetable labels. */
export function sameTeachingClass(course: TimetableLesson, title: string, group: string) {
  const normalize = (s: string) => s.normalize('NFKD').replace(/\p{M}/gu, '').toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, ' ').trim()
  const subject = normalize(course.subject?.name || ''), expectedGroup = normalize(group)
  return !!subject && !!expectedGroup && (' ' + normalize(title) + ' ').includes(' ' + subject + ' ')
    && normalize(course.groupNames.join(', ')) === expectedGroup
}

/** Narrow simultaneous lessons by provider identity first, then by class and subject when available. */
export function timetableCandidates<T extends TimetableLesson>(atTime: T[], start: string, sourceId?: string, group = '', title = '') {
  const exact = atTime.filter(c => JSON.stringify([c.id, start]) === sourceId)
  if (exact.length) {
    return exact
  }
  if (atTime.length <= 1) {
    return atTime
  }
  const same = title && group ? atTime.filter(c => sameTeachingClass(c, title, group)) : []
  return same.length ? same : atTime.filter(c => c.groupNames.join(', ') === group)
}

/** Resource returned by the teacher's own timetable. */
export interface PlanningClass {
  /** Opaque resource ID used for timetable lookups in this provider session. */
  N: string
  /** Display label returned with the resource. */
  L: string
  /** Provider resource kind passed back with the ID when requesting a timetable. */
  G: number
}

type Row = Record<string, unknown>
const object = (value: unknown) => value && typeof value === 'object' && !Array.isArray(value) ? value as Row : undefined
const valueOf = (value: unknown) => object(value)?.V ?? value
const rows = (value: unknown) => {
  const values = valueOf(value)
  return Array.isArray(values) && values.every(value => object(value)) ? values as Row[] : undefined
}

/** A session owns its resource identifiers. Retain only a few recent selections in memory. */
export class RecentReads<T> {
  private entries = new Map<string, { value: T, until: number }>()

  /** Look up an unexpired selection in this session. Missing and expired keys return undefined. */
  get(key: string) {
    const entry = this.entries.get(key)
    if (entry && entry.until > Date.now()) {
      return entry.value
    }
    this.entries.delete(key)
  }

  /** Refresh the lifetime for this key, evicting the oldest insertion when the cache is full. */
  put(key: string, value: T) {
    this.entries.delete(key)
    if (this.entries.size >= 8) {
      this.entries.delete(this.entries.keys().next().value!)
    }
    this.entries.set(key, { value, until: Date.now() + 120_000 })
    return value
  }
}

/** Select one explicitly teacher-owned service. A subject may have several teaching teams. */
export function planningResources(response: unknown, subject: { id: string, name: string }) {
  const services = rows(object(response)?.listeMatieres)?.filter(row => row.estUneMatiereDuProf === true)
  if (!services) {
    return
  }
  const exact = services.filter(row => row.N === subject.id)
  const selected = exact.length ? exact : services.filter(row => row.L === subject.name)
  if (selected.length !== 1) {
    return
  }
  const resources = rows(selected[0]!.listeRessources)
  if (resources?.length && resources.every(r => typeof r.N === 'string' && r.N)) {
    return resources.map(r => ({ N: r.N }))
  }
}

/** Retain only the lesson fields used by the notebook, excluding attendance and student data. */
export function planningCourses(response: unknown) {
  const list = rows(object(response)?.listeCours)
  if (!list) {
    return
  }
  const parts = (items: unknown) => rows(items)?.map(({ N, L, descriptif, categorie, ListePieceJointe, cours, PourLe }) =>
    ({ N, L, descriptif, categorie, ListePieceJointe, cours, PourLe }))
  return list.map(({ N, date, numeroSemaine, annulation, avecEdition, cdt }) => {
    const journal = object(valueOf(cdt))
    // Keep an unreadable journal distinct from an absent one, so it never reads as an empty lesson.
    return { N, date, numeroSemaine, annulation, avecEdition, cdt: cdt == null
      ? undefined
      : !journal
          ? false
          : {
              N: journal.N,
              cours: journal.cours,
              verrouille: journal.verrouille,
              estCDTVide: journal.estCDTVide,
              listeContenus: parts(journal.listeContenus),
              ListeTravailAFaire: parts(journal.ListeTravailAFaire)
            } }
  })
}

/** PRONOTE encodes school wall times in the SDK's local timezone. */
export function journalDateTime(d: Date) {
  const pad = (n: number) => String(n).padStart(2, '0')
  return `${pad(d.getDate())}/${pad(d.getMonth() + 1)}/${d.getFullYear()} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`
}

/** Adapt one unambiguous planning occurrence to the journal reader. Never use this projection to write. */
export function planningJournal(courses: ReturnType<typeof planningCourses>, course: { id: string, startDate: Date }, week: number) {
  const date = journalDateTime(course.startDate)
  const matches = courses?.filter(c => c.N === course.id && c.numeroSemaine === week && valueOf(c.date) === date)
  if (matches?.length !== 1) {
    return
  }
  const slot = matches[0]!
  if (slot.annulation || slot.avecEdition !== true) {
    return
  }
  // Only a detailed read can establish that a first entry is possible for a blank slot.
  const journal = object(valueOf(slot.cdt))
  if (journal?.verrouille !== false || journal.estCDTVide === true) {
    return
  }
  const reference = object(valueOf(journal.cours))?.N
  if (reference !== '0' && reference !== course.id) {
    return
  }
  // Only fully described lists can replace the detailed read, including explicit empty lists.
  const contents = rows(journal.listeContenus), homework = rows(journal.ListeTravailAFaire)
  if (!contents || !homework) {
    return
  }
  // Detailed reads resolve document library references and distinguish homework given in another lesson.
  if ([...contents, ...homework].some(part => rows(part.ListePieceJointe)?.length !== 0
    || (part.descriptif != null && typeof valueOf(part.descriptif) !== 'string'))) {
    return
  }
  if (homework.some(task => !object(valueOf(task.cours))?.N || object(valueOf(task.cours))?.N === '0')) {
    return
  }
  return { listeCahiersDeTexte: { V: [{
    ...journal,
    cours: { V: { N: course.id } },
    listeContenus: { V: contents },
    ListeTravailAFaire: { V: homework }
  }] } }
}

/** Last provider version stored for one journal section. */
export interface ObservedSection {
  /** Stored journal section name, used to match the corresponding remote section. */
  field: string
  /** Serialized last native observation, or null when no comparison baseline is available. */
  native_observed: string | null
}

/**
 * A week shared by another lesson's read may predate this lesson's last detailed read, possibly on another server.
 * Use it only when it repeats what was last observed, so the comparison cannot restore older content or types.
 * A missing journal has no `remote` sections and must match empty observations.
 */
export function repeatsLastRead(observed: ObservedSection[], remote: Record<string, unknown> | undefined, knownCategories: unknown, categories: unknown) {
  if (observed.some(({ field, native_observed }) => native_observed != null
    && JSON.stringify(remote?.[field] ?? []) !== native_observed)) {
    return false
  }
  return !remote || knownCategories === undefined || JSON.stringify(knownCategories) === JSON.stringify(categories)
}
