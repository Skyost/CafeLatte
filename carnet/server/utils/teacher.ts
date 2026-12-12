import { validLibraryEdit } from '../pronote/document-library'
import { validLibraryId } from '../../shared/lesson-document'
import { categoryReadState, journalIsReadOnly } from '../../shared/teacher-journal'
import { entPortals, entPortal } from '../../shared/ent-portals'
import { teacherQr } from '../../shared/teacher-qr'
import { teacherPortal, isPronoteHost } from '../../shared/pronote-portal'
import { calendarJournal } from '../../shared/pronote-calendar'
import { homeworkText } from '../../shared/assignments'
import { isError, type H3Event } from 'h3'
import { database } from '#platform'
import type { JournalField } from '../../shared/journal'
import type { Database } from './platform-types'

interface TeacherLink {
  identity: string
  native_id: string | null
  device: string | null
  /** Only a refusal of the current saved device requires a new pairing. */
  device_rejected: number
  url: string | null
  portal: string
  label: string
}
function school(event: H3Event, raw: unknown) {
  let url: URL
  try {
    url = teacherPortal(String(raw))
  }
  catch {
    problem(400, 'Saisissez le code UAI ou l’adresse HTTPS de l’Espace Professeurs.')
  }
  if (!isPronoteHost(url.hostname, instanceConfig(event).pronote.hosts)) {
    problem(400, 'Ce serveur PRONOTE doit être ajouté à CAFELATTE_PRONOTE_HOSTS sur votre serveur.')
  }
  return url.href
}
function schoolsFor(db: Database, email: string) {
  return db.rows<TeacherLink>(
    'SELECT portal,identity,label,native_id,url,device,device_rejected FROM teacher_links WHERE email=? ORDER BY portal',
    email
  )
}
function requireDevice(portal: string): never {
  throw createError({
    statusCode: 409,
    data: {
      code: 'teacher_login_required',
      portal,
      message: 'Reliez votre compte professeur dans la rubrique Pronote pour continuer.'
    }
  })
}

/** Describe connected schools and the available login choices without returning credentials. */
export async function teacherStatus(event: H3Event, email: string) {
  const db = await database(event)
  const schools = await schoolsFor(db, email)
  const prompts = await pendingTeacherPins(event, db)
  return {
    schools: await Promise.all(schools.map(async ({ portal, label, device, device_rejected }) => {
      const prompt = prompts.find(row => row.portal === portal)
      const challenge = prompt && device && prompt.device_version === await digest(device) ? prompt.id : undefined
      return { portal, label, challenge, renewalRequired: !challenge && Boolean(device_rejected) }
    })),
    // The previous web client iterates windows when opening the connection settings.
    windows: [],
    mode: null,
    portal: schools[0]?.portal || instanceConfig(event).pronote.defaultPortal || '',
    label: schools[0]?.label || '',
    native: true,
    entPortals: entPortals(instanceConfig(event).pronote.entPortals)
  }
}
async function readPublishedLesson(
  event: H3Event,
  db: Database,
  email: string,
  id: string,
  link: TeacherLink,
  refreshFeed: boolean,
  nativeOnly = false
) {
  const [feed] = await db.rows<{ url: string, last_refresh: number }>(
    'SELECT url,last_refresh FROM teacher_links WHERE email=? AND identity=? AND url IS NOT NULL',
    email,
    link.identity
  )
  if ((!feed || nativeOnly) && !link.device) {
    requireDevice(link.portal)
  }
  let rateLimited = false
  async function readDirect(preview: boolean) {
    const item = await journalItem(db, email, id)
    const source = (item.data.sourceSnapshot as typeof item.data | undefined) || item.data
    if (!link.device || !source.start) {
      return
    }
    try {
      const direct = await exchangeDeviceJournal(event, db, email, link, item, { action: 'read', preview })
      if (direct) {
        return direct
      }
      if (!nativeOnly && !feed) {
        problem(409, 'La séance ne correspond plus au créneau de cet établissement.')
      }
    }
    catch (error) {
      // A rejected device link must be renewed, so the reconnection is offered instead of a stale type.
      if (nativeOnly || !feed || (isError(error) && (error.data as { code?: string } | undefined)?.code === 'teacher_login_required')) {
        throw error
      }
      if (import.meta.dev) {
        console.warn('[pronote] Relecture du type impossible :', error)
      }
      rateLimited = isError(error) && error.statusCode === 429
    }
  }
  // The notebook refreshes the calendar on its own. Downloading it here only helps when the
  // direct read cannot place the lesson, for instance after it moved in PRONOTE.
  let direct = await readDirect(refreshFeed && !nativeOnly)
  if (!direct && nativeOnly) {
    throw createError({
      statusCode: 409,
      data: { code: 'journal_unreadable', message: 'PRONOTE n’a pas permis de relire le cahier de cette séance.' }
    })
  }
  if (!direct && refreshFeed && feed && Date.now() - feed.last_refresh > 60000) {
    await limit(event, 'refresh-feed:' + email, 10, 600000)
    await syncFeed(event, email, feed.url, link)
    await db.run(
      'UPDATE teacher_links SET last_refresh=? WHERE email=? AND identity=? AND url=?',
      Date.now(),
      email,
      link.identity,
      feed.url
    )
    if (link.device && !rateLimited) {
      direct = await readDirect(false)
    }
  }
  if (direct) {
    return direct
  }
  const { data } = await journalItem(db, email, id)
  const journal = calendarJournal((data.sourceDescription as string) || '')
  const local = { content: data.content || '', homework: data.homework || '' }
  const remote = {
    content: journal?.content ?? null,
    homework: journal ? homeworkText(journal.assignments) : null
  }
  const state = (field: JournalField) =>
    !journal ? 'unpublished' : local[field] === remote[field] ? 'published' : 'localDraft'
  const journalAccess = data.journalAccess
  const hasContent = Boolean(data.lessonCategories?.length || journal?.lessonTitle || journal?.content)
  return {
    provider: 'calendar',
    connectPortal: !link.device && !journalIsReadOnly(journalAccess) ? link.portal : undefined,
    categories: data.lessonCategories,
    categoryState: link.device ? categoryReadState(undefined, journalAccess, hasContent, rateLimited, Boolean(data.lessonCategories?.length)) : undefined,
    journalAccess,
    key: '',
    fields: {
      content: {
        state: state('content')
      },
      homework: {
        state: state('homework')
      }
    },
    local,
    remote
  }
}
type TeacherInput = Record<string, any>
const deviceActions = ['deviceQr', 'devicePassword', 'devicePin']

/** Dispatch a teacher connection or journal action within the signed-in account. */
export async function teacherAction(event: H3Event, email: string, input: TeacherInput) {
  const db = await database(event)
  if (input.action === 'entStart') {
    const portal = school(event, input.portal)
    try {
      return { portal, entUrl: entPortal(input.ent, instanceConfig(event).pronote.entPortals)?.url || portal }
    }
    catch (error) {
      problem(400, (error as Error).message)
    }
  }
  if (input.action === 'warm') {
    // Outside the journal lock, so a lesson opened right after the warm-up is never told to wait.
    await limit(event, 'warm-teacher:' + email, 30, 600000)
    const link = (await schoolsFor(db, email)).find(s => s.identity === input.schoolId)
    if (link?.device) {
      await warmTeacherDevice(event, db, email, link)
    }
    return { ready: Boolean(link?.device) }
  }
  // Explicit journal checks may overlap an automatic timetable import. Keep previews short.
  const interactive = deviceActions.includes(input.action) || ['resource', 'library'].includes(input.action)
    || (input.action === 'read' && input.nativeOnly === true)
  return journalLock(event, db, email, async () => {
    if (deviceActions.includes(input.action)) {
      return pairDevice(event, email, input)
    }
    const schools = await schoolsFor(db, email)
    const requested = input.portal ? school(event, input.portal) : undefined
    if (input.action === 'unlink') {
      return unlinkSchool(db, email, schools, requested || (schools.length === 1 ? schools[0]!.portal : ''))
    }
    const item = await journalItem(db, email, String(input.itemId))
    const link = schools.find(s => s.identity === item.data.schoolId)
    if (!link || (requested && requested !== link.portal)) {
      problem(409, 'Reliez le compte professeur de cet établissement et importez son emploi du temps.')
    }
    if (input.action === 'resource' || input.action === 'library') {
      if (input.action === 'resource' && (typeof input.name !== 'string' || !input.name.trim() || input.name.length > 500 || (input.libraryId !== undefined && !validLibraryId(input.libraryId)))) {
        problem(400, 'Nom de document invalide.')
      }
      if (!link.device) {
        requireDevice(link.portal)
      }
      const source = (item.data.sourceSnapshot as typeof item.data | undefined) || item.data
      if (!source.start) {
        problem(409, 'Cette séance doit avoir une date.')
      }
      if (input.action === 'library') {
        if (input.edit !== undefined && !validLibraryEdit(input.edit)) {
          problem(400, 'Modification de bibliothèque invalide.')
        }
        return teacherDocumentLibrary(event, db, email, link, source, input.edit)
      }
      return teacherDeviceResource(event, db, email, link, source.start, source.group || '', input.name, source.sourceId, input.libraryId)
    }
    if (input.action === 'read') {
      const result = await readPublishedLesson(event, db, email, item.id, link, input.preferCalendar === true || !link.device, input.nativeOnly === true)
      // The read may update the lesson. Returning it lets the editor open without reloading the notebook.
      return { ...result, item: await journalItem(db, email, item.id) }
    }
    if (link.device) {
      const result = await exchangeDeviceJournal(event, db, email, link, item, input)
      if (result) {
        return result
      }
    }
    if (!link.device) {
      requireDevice(link.portal)
    }
    problem(409, 'Cette séance ne permet pas cette modification. Relisez le cahier ou ouvrez votre Espace Professeurs.')
  }, interactive ? 'interactive' : input.action === 'read' ? 'preview' : 'none')
}
async function pairDevice(event: H3Event, email: string, input: TeacherInput) {
  let qr
  if (input.action === 'deviceQr') {
    try {
      qr = teacherQr(input.qr)
    }
    catch (error) {
      problem(400, (error as Error).message)
    }
  }
  const portal = school(event, qr ? qr.url.replace(/\/(?:mobile\.)?professeur\.html$/, '/professeur.html') : input.portal)
  return pairTeacherDevice(event, email, input, portal, qr)
}

async function unlinkSchool(db: Database, email: string, schools: TeacherLink[], portal: string) {
  const target = schools.find(s => s.portal === portal)
  if (!target) {
    problem(404, 'Choisissez un établissement lié.')
  }
  const itemIds = 'SELECT id FROM items WHERE email=? AND json_extract(data,\'$.schoolId\')=?'
  await db.batch([
    {
      sql: 'DELETE FROM teacher_challenges WHERE portal=? AND owner IN (SELECT digest FROM sessions WHERE email=?)',
      args: [portal, email]
    },
    ...['teacher_pending', 'teacher_course_pairs', 'journal_pairs', 'journal_links'].map(table => ({
      sql: 'DELETE FROM ' + table + ' WHERE email=? AND item_id IN (' + itemIds + ')',
      args: [email, email, target.identity]
    })),
    ...['teacher_windows', 'teacher_links'].map(table => ({
      sql: 'DELETE FROM ' + table + ' WHERE email=? AND portal=?',
      args: [email, portal]
    }))
  ])
  return { ok: true }
}
