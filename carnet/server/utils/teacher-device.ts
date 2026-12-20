import type { LibraryEdit } from '../../shared/document-library'
import { editLibraryResource, libraryResources, libraryRows } from '../pronote/document-library'
import { draftSection, publicationDate, publishesOtherDrafts, publishSection, readSection, sectionChange } from '../pronote/journal-parts'
import { assignmentDate } from '../../shared/journal-blocks'
import {
  changeDeviceCategory,
  deviceJournalPage,
  type DeviceJournalPage,
  hasPriorJournal,
  journalSlot,
  recordJournalRead,
  reviewJournalPage,
  schoolCategories
} from '../pronote/device-journal'
import type { ItemData, PlannerItem } from '../../shared/planner'
import { needsJournalReview } from '../../shared/pronote-calendar'
import { type JournalField, journalFields } from '../../shared/journal'
import {
  applyLessonCategories,
  categoryReadState,
  journalIsReadOnly,
  nativeJournal
} from '../../shared/teacher-journal'
import { Buffer } from 'node:buffer'
import { validCategoryBlocks } from '../../shared/lesson-categories'
import { webUrl } from '../../shared/lesson-document'
import { type H3Event, isError } from 'h3'
import { Temporal } from '@js-temporal/polyfill'
import type { RefreshInformation, SessionHandle, TimetableClassLesson } from '@blockshub/pawnote-lts'
import type { Database } from './platform-types'
import { createSessionCache } from './session-cache'
import { type ObservedSection, repeatsLastRead, sameTeachingClass, timetableCandidates } from '../pronote/weekly-planning'

/**
 * Refresh information paired with the device UUID used at login. Persist this payload only through
 * the teacher-device vault.
 */
export type DeviceCredentials = {
  /** Device identifier supplied alongside the rotating refresh token. */
  deviceUUID: string
  /** Most recently confirmed login information returned by PRONOTE. */
  refresh: RefreshInformation
}
/**
 * Database projection for one account’s linked establishment. Portal and teacher identity scope
 * session reuse.
 */
export type DeviceSchool = {
  /** Optional display name recorded when linking the teacher. */
  label?: string
  /** Persistent link identity retained when renewing a connection. */
  identity: string
  /** PRONOTE portal whose origin the device transport may contact. */
  portal: string
  /** Instance-keyed identifier derived from the portal and PRONOTE username when available. */
  native_id: string | null
  /** Sealed device credentials, or null until device pairing succeeds. */
  device: string | null
  /** Sealed teacher calendar export URL, when the link includes a feed. */
  url: string | null
}

const rateLimitMessage = 'PRONOTE limite temporairement les connexions. Réessayez dans quelques minutes.'

/**
 * Translate PRONOTE throttling or a suspended IP into HTTP 429. An existing
 * 429 is rethrown unchanged. Other failures return to the caller for handling.
 */
export function propagateRateLimit(error: unknown, sdk: Pawnote) {
  if (isError(error) && error.statusCode === 429) {
    throw error
  }
  if (error instanceof sdk.RateLimitedError || error instanceof sdk.SuspendedIPError) {
    problem(429, rateLimitMessage)
  }
}

/**
 * Create an unauthenticated SDK session for one portal. Requests are restricted to
 * that origin, use a timeout, and bound the response size. Callers perform the
 * appropriate login before requesting teacher data.
 */
export async function pronoteClient(portal: string) {
  const sdk = await import('../pronote/pawnote')
  const session = sdk.createSessionHandle(async (req) => {
    if (req.url.origin !== new URL(portal).origin) {
      throw Error('Adresse PRONOTE inattendue.')
    }
    const res = await fetch(req.url.href, {
      method: req.method,
      headers: req.headers,
      body: req.content,
      redirect: 'manual',
      signal: AbortSignal.timeout(12000)
    })
    if (res.status === 429) {
      problem(429, rateLimitMessage)
    }
    if (!res.ok) {
      problem(502, 'Le portail PRONOTE est indisponible. Réessayez plus tard.')
    }
    return {
      status: res.status,
      headers: res.headers,
      content: await limitedText(res.body, 4000000)
    }
  })
  return { sdk, session }
}
/**
 * Serialize the account and portal as an unambiguous key for sealing credentials and caching
 * sessions.
 */
export const deviceStorageOwner = (email: string, portal: string) => JSON.stringify([email, portal])

type Pawnote = typeof import('../pronote/pawnote')
// Each lesson read used to sign in to PRONOTE again. Reuse a signed-in session briefly.
const sessions = createSessionCache<{ sdk: Pawnote, session: SessionHandle }>({
  idle: 4 * 60_000,
  lifetime: 20 * 60_000,
  limit: 200
})

/** An interactive login has already produced a usable session for the next lesson. */
export function rememberTeacherSession(email: string, portal: string, device: string, client: { sdk: Pawnote, session: SessionHandle }) {
  sessions.remember(deviceStorageOwner(email, portal), device, client)
}

/** Release this process's teacher sessions when the notebook is erased. */
export function forgetTeacherSessions(email: string) {
  sessions.forget(key => JSON.parse(key)[0] === email)
}

/**
 * PRONOTE accepts concurrent sign-ins with one device token but keeps only the token issued last.
 * Serialize rotations per account and portal across servers, and always start from the stored token.
 */
export function withTeacherDeviceLease<T>(event: H3Event, db: Database, email: string, portal: string, work: () => Promise<T>) {
  const operation = deviceLease(db, email, portal, work)
  // Keep the rotation alive on Workers even if the user closes the tab during sign-in.
  // Scheduled tasks have no HTTP request and already await the operation.
  event.waitUntil?.(operation.catch(() => {}))
  return operation
}

async function deviceLease<T>(db: Database, email: string, portal: string, work: () => Promise<T>) {
  const nonce = crypto.randomUUID(), deadline = Date.now() + 20_000
  for (;;) {
    const now = Date.now()
    const lease = await db.rows(
      `INSERT INTO teacher_device_leases VALUES(?,?,?,?) ON CONFLICT(email,portal)
      DO UPDATE SET nonce=excluded.nonce,expires=excluded.expires WHERE expires<=? RETURNING nonce`,
      email, portal, nonce, now + 120_000, now
    )
    if (lease.length) {
      break
    }
    if (now >= deadline) {
      problem(503, 'La connexion à PRONOTE est déjà en cours. Réessayez dans un instant.')
    }
    await new Promise(resolve => setTimeout(resolve, 250))
  }
  try {
    return await work()
  }
  finally {
    await db.run('DELETE FROM teacher_device_leases WHERE email=? AND portal=? AND nonce=?', email, portal, nonce)
  }
}

function reconnect(portal: string, message: string): never {
  throw createError({ statusCode: 409, data: { code: 'teacher_login_required', portal, message } })
}

const pinRequired = 'PRONOTE demande votre PIN de sécurité. Confirmez-le dans la rubrique Pronote.'

/**
 * A successful authentication can invalidate the previous token before PRONOTE returns
 * the teacher profile. Save it at the SDK hand-off, even if the profile request fails.
 */
export async function rotateTeacherToken(
  event: H3Event, db: Database, email: string, portal: string, current: string,
  session: SessionHandle, login: (credentials: DeviceCredentials) => Promise<RefreshInformation>
) {
  const key = deviceStorageOwner(email, portal)
  const credentials: DeviceCredentials = JSON.parse(await unseal(event, 'prof-device', key, current))
  let device: string | undefined
  session.onRefresh = async (refresh) => {
    if (refresh.kind !== 8 || !refresh.token || !refresh.username || refresh.username !== credentials.refresh.username) {
      problem(409, 'PRONOTE n’a pas confirmé le compte associé.')
    }
    const sealed = await seal(event, 'prof-device', key, JSON.stringify({ ...credentials, refresh }))
    const stored = await db.rows(
      'UPDATE teacher_links SET device=?,device_rejected=0 WHERE email=? AND portal=? AND device=? RETURNING identity',
      sealed, email, portal, current
    )
    if (!stored.length) {
      problem(409, 'La liaison PRONOTE a changé. Rouvrez la séance.')
    }
    device = sealed
  }
  try {
    await login(credentials)
    if (!device) {
      problem(502, 'PRONOTE n’a pas confirmé le renouvellement de la connexion.')
    }
    return device
  }
  finally {
    // Cached sessions must not retain an HTTP request or a database binding.
    delete session.onRefresh
  }
}

async function resumeTeacherDevice(event: H3Event, db: Database, email: string, school: DeviceSchool) {
  const { portal } = school
  return withTeacherDeviceLease(event, db, email, portal, async () => {
    // Another server may have rotated the token while this request waited.
    const [link] = await db.rows<{ device: string | null }>(
      'SELECT device FROM teacher_links WHERE email=? AND portal=? AND identity=?', email, portal, school.identity
    )
    if (!link?.device) {
      reconnect(portal, 'Reliez votre compte professeur dans la rubrique Pronote.')
    }
    const current = link.device
    const version = await digest(current)
    // A refresh from a second device or a scheduled task must not invalidate an
    // outstanding PIN exchange. Only its originating session can complete it.
    const now = Date.now()
    const prompts = await db.rows<{ owner: string, device_version: string | null }>(
      `SELECT c.owner,c.device_version FROM teacher_challenges c JOIN sessions s ON s.digest=c.owner
       WHERE s.email=? AND c.portal=? AND c.expires>? AND s.expires>?
         AND (c.device_version IS NULL OR c.device_version=?)`,
      email, portal, now, now, version
    )
    if (prompts.length) {
      const owner = event.node && await digest(tokenFor(event))
      if (prompts.some(row => row.owner === owner && row.device_version === version)) {
        reconnect(portal, pinRequired)
      }
      problem(409, 'Une confirmation par PIN est en cours. Terminez-la sur l’appareil qui a lancé la connexion.')
    }
    const { sdk, session } = await pronoteClient(portal)
    try {
      const device = await rotateTeacherToken(event, db, email, portal, current, session, async ({ refresh, deviceUUID }) => {
        try {
          return await sdk.loginToken(session, { ...refresh, deviceUUID })
        }
        catch (error) {
          if (!(error instanceof sdk.SecurityError)) {
            throw error
          }
          const prompt = await teacherSecurityStep(event, db, portal, session, error.handle, deviceUUID, version)
          if (prompt) {
            reconnect(portal, pinRequired)
          }
          return finishTeacherSecurity(session, error.handle, deviceUUID)
        }
      })
      return { sdk, session, device }
    }
    catch (error) {
      propagateRateLimit(error, sdk)
      if (isError(error)) {
        throw error
      }
      if (error instanceof sdk.BadCredentialsError) {
        // A late refusal must never flag credentials already replaced by another sign-in.
        await db.run(
          'UPDATE teacher_links SET device_rejected=1 WHERE email=? AND portal=? AND device=? AND device_rejected=0',
          email, portal, current
        )
        reconnect(portal, 'PRONOTE a refusé la connexion enregistrée. Reliez à nouveau cet établissement avec un QR ou vos identifiants PRONOTE.')
      }
      problem(502, 'La session de lecture PRONOTE est temporairement indisponible.')
    }
  })
}

function withTeacherSession<T>(
  event: H3Event,
  db: Database,
  email: string,
  school: DeviceSchool,
  work: (sdk: Pawnote, session: SessionHandle) => Promise<T>
) {
  return sessions.use(
    deviceStorageOwner(email, school.portal),
    school.device,
    async () => {
      const { sdk, session, device } = await resumeTeacherDevice(event, db, email, school)
      return {
        session: {
          sdk,
          session
        },
        version: device
      }
    },
    async ({ sdk, session }) => {
      try {
        return await work(sdk, session)
      }
      catch (error) {
        propagateRateLimit(error, sdk)
        throw error
      }
    }
  )
}

/** Sign in ahead of a lesson read, so opening the lesson reuses a ready session. */
export async function warmTeacherDevice(event: H3Event, db: Database, email: string, school: DeviceSchool) {
  await withTeacherSession(event, db, email, school, async () => undefined)
}

/** Import the timetable using the teacher's linked device credentials. */
export async function refreshTeacherDevice(event: H3Event, db: Database, email: string, school: DeviceSchool) {
  return withTeacherSession(event, db, email, school, async (sdk, session) => {
    try {
      return await importDeviceTimetable(event, email, school, session)
    }
    catch (error) {
      propagateRateLimit(error, sdk)
      problem(502, 'L’emploi du temps PRONOTE est indisponible. Réessayez dans un instant.')
    }
  })
}

// PRONOTE timetable dates use the school's wall clock in the SDK's local timezone.
async function deviceCourse(event: H3Event, sdk: Pawnote, session: SessionHandle, data: ItemData, preview = false) {
  const source = (data.sourceSnapshot as ItemData | undefined) ?? data
  const wall = Temporal.Instant.from(source.start!).toZonedDateTimeISO(instanceConfig(event).calendar.timezone)
  const localDate = new Date(wall.year, wall.month - 1, wall.day, wall.hour, wall.minute)
  const week = sdk.translateToWeekNumber(localDate, session.instance.firstMonday)
  const table = await sdk.timetableFromWeek(session, week, preview)
  const atTime = table.classes.filter((c): c is TimetableClassLesson => c.is === 'lesson' && c.startDate.getTime() === localDate.getTime())
  const courses = timetableCandidates(atTime, source.start!, source.sourceId, source.group, source.title)
  const course = courses[0]
  if (courses.length !== 1 || !course) {
    throw createError({
      statusCode: 409,
      data: {
        code: 'journal_unreadable',
        message: courses.length ? 'Plusieurs cours peuvent correspondre à cette séance dans PRONOTE.' : 'PRONOTE ne retrouve pas cette séance à l’horaire prévu.'
      }
    })
  }
  const exact = source.sourceId === JSON.stringify([course.id, source.start])
  const sameClass = sameTeachingClass(course, source.title, source.group || '')
  const blankSlot = table.blankSlots.has(course.id) && !course.canceled && sameClass
    ? journalSlot(course, session.instance)
    : undefined
  const initialSlot = blankSlot && !hasPriorJournal(data) ? blankSlot : undefined
  return { course, week, planningClass: table.planningClasses.get(course.id), identified: exact || sameClass, initialSlot, blankSlot }
}

/** A first entry has no remote baseline. Never import an inferred empty section over a draft. */
function initialSection(data: ItemData, field: JournalField) {
  const parts = localParts(data, field)
  return parts.length ? { state: 'write', value: nativeSummary(field, parts) } : { state: 'equal' }
}

/**
 * Resolve the original imported occurrence again on every request. Local moves and
 * similarly named classes must never redirect a publication to a different lesson.
 */
export async function exchangeDeviceJournal(event: H3Event, db: Database, email: string, school: DeviceSchool,
  item: PlannerItem, input: {
    preview?: boolean
    action?: string
    field?: unknown
    key?: unknown
    value?: unknown
    expected?: unknown
    publishWholeJournal?: unknown
    blocks?: unknown
    index?: unknown
  }) {
  const source = item.data.sourceSnapshot as ItemData | undefined
  if (!item.data.fromFeed || !source?.start || ['council', 'excluded'].includes(String(source.sourceCalendarKind)) || source.sourceStatus === 'cancelled' || source.sourceStatus === 'absent'
    || item.data.sourceStatus === 'absent' || item.data.schoolId !== school.identity) {
    return
  }
  return withTeacherSession(event, db, email, school, async (sdk, session) => {
    const review = input.action === 'read' && (needsJournalReview(item.data) || item.data.nativeJournalBlank)
    const preview = input.action === 'read' && input.preview === true && !review
    const { course, week, planningClass, identified, initialSlot, blankSlot } = await deviceCourse(event, sdk, session, item.data, preview)
    if (course.is !== 'lesson' || course.canceled) {
      return
    }
    if (!identified && input.action !== 'read') {
      return
    }
    const read = () => sdk.teacherLessonJournal(session, course, week)
    const planned = preview && identified ? await sdk.teacherPlanningJournal(session, planningClass, course, week) : undefined
    const plannedNative = planned && nativeJournal(planned.journal, course.id)
    const plannedPage = planned && deviceJournalPage(planned.journal, course.id)
    // The planning view can omit homework origins or attachment details. Fall back for incomplete journals.
    const complete = !!plannedPage?.assignments && !!plannedNative?.categories
    const usePlanning = complete && (!planned!.cached || repeatsLastRead(
      await db.rows<ObservedSection>('SELECT field,native_observed FROM journal_links WHERE email=? AND item_id=?', email, item.id),
      plannedPage && readSection(plannedPage), item.data.lessonCategories, plannedNative!.categories))
    const raw = usePlanning ? planned!.journal : await read()
    const page = !identified
      ? undefined
      : review
        ? reviewJournalPage(raw, course.id, item.data, blankSlot)
        : deviceJournalPage(raw, course.id, input.action === 'read', initialSlot)
    if (!page) {
      const native = nativeJournal(raw, course.id)
      // A time match alone cannot establish a lock or identify another lesson's content.
      if (!identified && !native.missing) {
        return
      }
      if (input.action !== 'read') {
        if (native.missing) {
          problem(409, 'Impossible de vérifier le cahier de cette séance dans PRONOTE. Rouvrez la séance avant de réessayer.')
        }
        return
      }
      // An inconclusive read preserves the established permission.
      const access = native.access ?? item.data.journalAccess
      if (item.data.journalAccess !== access) {
        await storeItem(db, email, item.id, item.revision, false, { ...item.data, journalAccess: access })
      }
      return {
        provider: 'device',
        journalAccess: access,
        journalMissing: native.missing,
        categories: identified ? native.categories : undefined,
        categoryState: categoryReadState(native, access, !!item.data.content, false, !!item.data.lessonCategories?.length),
        fields: {
          content: {
            state: 'unavailable'
          },
          homework: {
            state: 'unavailable'
          }
        },
        key: '',
        remote: {},
        local: {}
      }
    }
    const snapshotKey = (page: DeviceJournalPage, local: PlannerItem) => digest(JSON.stringify([
      school.identity, item.id, source.start, page.initial, page.journal, page.nextDue, local.revision
    ])).then(hash => 'device:' + hash)

    const today = Temporal.Now.plainDateISO(instanceConfig(event).calendar.timezone).toString()
    // A missing override preserves the school's schedule, including an undated journal.
    const publishOn = item.data.publicationDate ?? item.data.publicationMode
    async function compare(page: DeviceJournalPage) {
      const remote = readSection(page)
      // Unlike a first draft, a confirmed removal has a real, empty remote version.
      const firstEntry = page.initial && !review && !item.data.nativeJournalBlank
      const metadata = nativeJournal({
        listeCahiersDeTexte: {
          V: [page.journal]
        }
      }, course.id)
      const fields: Record<string, { state: string, value?: string, reason?: string, whole?: boolean }> = {}
      for (const field of journalFields) {
        if (field === 'homework' && !page.assignments) {
          fields[field] = { state: 'unavailable' }
          continue
        }
        const status = firstEntry
          ? initialSection(item.data, field)
          : await observeNativeParts(db, email, item.id, field, remote, { library: page.library })
        fields[field] = status
        if (!usePlanning && status.state === 'write') {
          if (journalIsReadOnly(metadata.access)) {
            fields[field] = { state: 'localDraft' }
            continue
          }
          const current = await journalItem(db, email, item.id)
          try {
            sectionChange(page, field, localParts(current.data, field))
            fields[field] = { ...status, whole: publishesOtherDrafts(page, field, today, publishOn) }
          }
          catch (e) { fields[field] = { state: 'nativeManual', reason: (e as Error).message } }
        }
      }
      let latest = await journalItem(db, email, item.id)
      const data: ItemData = { ...latest.data, journalAccess: metadata.access }
      recordJournalRead(data, page)
      if (metadata.categories) {
        applyLessonCategories(data, metadata.categories)
      }
      // Keep the visibility date observed in PRONOTE, so the editor can show it next to the requested one.
      const observed = assignmentDate(page.publication)
      if (observed) {
        data.journalPublication = observed
      }
      else {
        delete data.journalPublication
      }
      if (!firstEntry && JSON.stringify(data) !== JSON.stringify(latest.data)) {
        latest = await storeItem(db, email, item.id, latest.revision, false, data)
      }
      const summary = (field: JournalField) => nativeSummary(field, localParts(latest.data, field))
      // Matching text needs a write only if the requested visibility date differs, including an unpublished draft.
      const moved = publicationDate(page, today, publishOn) !== assignmentDate(page.publication)
      if (!usePlanning && moved && journalFields.every(field => ['equal', 'pulled'].includes(fields[field]!.state))) {
        const field = draftSection(page)
        if (field) {
          fields[field] = { state: 'write', value: summary(field), whole: publishesOtherDrafts(page, field, today, publishOn) }
        }
      }
      return {
        latest,
        reply: {
          provider: 'device',
          key: usePlanning ? '' : await snapshotKey(page, latest),
          journalAccess: metadata.access,
          categories: metadata.categories,
          categoryDrafts: data.categoryDrafts || {},
          categoryState: categoryReadState(metadata, metadata.access, !!latest.data.content, false, !!latest.data.lessonCategories?.length),
          fields,
          remote: {
            content: nativeSummary('content', remote.content),
            homework: nativeSummary('homework', remote.homework)
          },
          local: {
            content: summary('content'),
            homework: summary('homework')
          },
          nextDue: page.nextDue,
          publication: page.publication,
          automaticPublication: !page.publication && !!draftSection(page)
        }
      }
    }

    if (input.action === 'categoryChoices' || input.action === 'categorySet') {
      const blocks = nativeJournal(raw, course.id).categories
      const index = Number.isInteger(input.index) ? Number(input.index) : -1
      const target = blocks?.[index]
      const requested = input.blocks
      if (input.key !== await snapshotKey(page, item) || !target || !blocks || !validCategoryBlocks(requested)
        || blocks.filter(b => b.key === target.key).length !== 1 || requested.length !== blocks.length
        || blocks.some((block, i) => {
          const other = requested[i]!
          return block.key !== other.key || block.title !== other.title || block.name !== other.name
        })) {
        problem(409, 'Le contenu a changé. Relisez la séance avant de choisir son type.')
      }
      const types = schoolCategories(await sdk.teacherJournalCategories(session))
      if (!types.size) {
        problem(409, 'PRONOTE n’a pas fourni de liste de types utilisable pour cet établissement.')
      }
      const options = [...types.keys()]
      const updated = { ...item.data, categoryOptions: options }
      if (input.action === 'categoryChoices') {
        const stored = JSON.stringify(item.data.categoryOptions) === JSON.stringify(options)
          ? item
          : await storeItem(db, email, item.id, item.revision, false, updated)
        return { options, key: await snapshotKey(page, stored) }
      }
      const category = typeof input.value === 'string' && types.get(input.value)
      if (!category || target.name === input.value) {
        problem(409, 'Choisissez un autre type proposé par cet établissement.')
      }
      const readPage = () => read().then(data => deviceJournalPage(data, course.id))
      const confirmed = await changeDeviceCategory(page, index, category, readPage, edit => sdk.saveTeacherLessonJournal(session, course, week, edit))
      const savedBlocks = confirmed && nativeJournal({
        listeCahiersDeTexte: {
          V: [confirmed.journal]
        }
      }, course.id).categories
      if (!savedBlocks?.some(b => b.key === target.key && b.name === input.value)) {
        problem(409, 'PRONOTE n’a pas confirmé le changement de type. Relisez la séance.')
      }
      applyLessonCategories(updated, savedBlocks)
      await storeItem(db, email, item.id, item.revision, false, updated)
      return { confirmed: true }
    }
    if (input.action === 'write' && input.key !== await snapshotKey(page, item)) {
      problem(409, 'La séance a changé. Comparez-la de nouveau avant de l’envoyer.')
    }
    const { latest, reply } = await compare(page)
    if (input.action !== 'write') {
      return reply
    }
    const field = input.field as JournalField
    if (reply.key !== input.key || !journalFields.includes(field) || reply.fields[field]?.state !== 'write'
      || reply.fields[field]?.value !== input.value || input.expected !== reply.remote[field]) {
      problem(409, 'Les versions ont changé. Comparez de nouveau la séance.')
    }
    const desired = localParts(latest.data, field)
    if (reply.fields[field]?.whole && input.publishWholeJournal !== true) {
      problem(409, 'Confirmez l’envoi des autres éléments du brouillon.')
    }
    const result = await publishSection({
      page,
      field,
      desired,
      categories: field === 'content' && desired.some(b => !b.id && 'plannedCategory' in b && b.plannedCategory)
        ? schoolCategories(await sdk.teacherJournalCategories(session))
        : undefined,
      today,
      publishOn,
      whole: input.publishWholeJournal === true,
      current: async () => (await journalItem(db, email, item.id)).revision === latest.revision,
      read: () => read().then(r => deviceJournalPage(r, course.id, false, page.initial ? initialSlot : undefined)),
      save: (change, files) => sdk.saveTeacherLessonJournal(session, course, week, change, files),
      upload: async (id, name) => {
        const bytes = await loadLessonFile(event, db, email, id)
        if (!bytes) {
          problem(404, 'Un fichier de la séance est introuvable.')
        }
        return sdk.uploadTeacherFile(session, school.portal, name, bytes)
      }
    })
    if (result.status === 'changed') {
      problem(409, 'La séance a changé. Comparez-la de nouveau avant de l’envoyer.')
    }
    if (result.status !== 'confirmed') {
      problem(409, 'PRONOTE n’a pas confirmé l’envoi. Relisez la séance avant tout nouvel envoi.')
    }
    const after = result.page
    // A confirmed upload has a provider identity. Adopt it only for the draft which was sent.
    await observeNativeParts(db, email, item.id, field, readSection(after), { confirmedRevision: latest.revision })
    return { ...(await compare(after)).reply, published: true }
  })
}

/** Read the catalogue supplied for this teacher, school and lesson. */
export async function teacherDocumentLibrary(event: H3Event, db: Database, email: string, school: DeviceSchool, data: ItemData, edit?: LibraryEdit) {
  return withTeacherSession(event, db, email, school, async (sdk, session) => {
    const { course, week, initialSlot } = await deviceCourse(event, sdk, session, data)
    async function read() {
      const raw = await sdk.teacherLessonJournal(session, course, week)
      const rows = libraryRows(raw), journal = deviceJournalPage(raw, course.id, true, initialSlot)
      if (!rows || !journal) {
        problem(409, 'PRONOTE ne propose pas de bibliothèque pour cette séance.')
      }
      return { rows, journal, writable: !journal.initial && journal.journal.verrouille === false }
    }
    const first = await read()
    const { page, confirmation } = edit
      ? await editLibraryResource(first, edit, read, (row, confirmed) => sdk.saveTeacherLibraryResource(session, course, week, row, confirmed), problem)
      : { page: first, confirmation: undefined }
    const resources = libraryResources(page.rows)
    if (!page.writable) {
      for (const resource of resources) {
        resource.manageable = false
      }
    }
    const attachedIds = new Set([...page.journal.contents, ...page.journal.work].flatMap(block =>
      ((block.ListePieceJointe as { V?: { N?: unknown }[] } | undefined)?.V || []).map(file => file.N)
    ))
    return { resources, attached: resources.filter(r => attachedIds.has(r.attachment.libraryId)).map(r => r.attachment), ...(confirmation && { confirmation }) }
  })
}

/** Resolve and retrieve an attachment in the context of its linked lesson. */
export async function teacherDeviceResource(event: H3Event, db: Database, email: string, school: DeviceSchool,
  data: ItemData, name: string, libraryId?: string) {
  const { sdk, files } = await withTeacherSession(event, db, email, school, async (sdk, session) => {
    const { course, week, initialSlot } = await deviceCourse(event, sdk, session, data)
    return { sdk, files: await sdk.teacherLessonAttachments(session, course, week, libraryId, initialSlot) }
  })
  const matches = libraryId ? files : files.filter(file => file.name === name)
  const file = matches[0]
  if (!file) {
    problem(404, 'Ce document ne figure plus dans la séance PRONOTE.')
  }
  if (matches.some(other => other.id !== file.id || other.url !== file.url)) {
    problem(409, 'Plusieurs documents portent ce nom dans la séance PRONOTE.')
  }
  if (file.kind === sdk.AttachmentKind.Link && webUrl(file.url)) {
    return { url: file.url }
  }
  const url = new URL(file.url, school.portal)
  if (file.kind !== sdk.AttachmentKind.File || url.origin !== new URL(school.portal).origin
    || !url.pathname.startsWith(new URL('FichiersExternes/', school.portal).pathname)) {
    problem(422, 'L’adresse de ce document PRONOTE est indisponible.')
  }
  const response = await fetch(url, { redirect: 'manual', signal: AbortSignal.timeout(15000) })
  const loginPage = response.headers.get('content-type')?.includes('text/html')
    && !response.headers.get('content-disposition')?.toLowerCase().startsWith('attachment')
  if (!response.ok || !response.body || loginPage) {
    problem(502, 'PRONOTE n’a pas transmis le fichier.')
  }
  const reader = response.body.getReader()
  const chunks: Buffer[] = []
  let size = 0
  try {
    for (;;) {
      const { done, value } = await reader.read()
      if (done) {
        break
      }
      size += value.length
      if (size > 8 * 1024 * 1024) {
        await reader.cancel()
        problem(413, 'Ce fichier dépasse la limite de huit mégaoctets.')
      }
      chunks.push(Buffer.from(value))
    }
  }
  finally { reader.releaseLock() }
  if (!size) {
    problem(502, 'PRONOTE a renvoyé un fichier vide.')
  }
  return { bytes: Buffer.concat(chunks).toString('base64'), name: file.name }
}
