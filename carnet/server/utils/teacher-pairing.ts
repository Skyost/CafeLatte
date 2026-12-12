import type { RefreshInformation, SessionHandle } from '@cafe-latte/pawnote'
import { Temporal } from '@js-temporal/polyfill'
import type { H3Event } from 'h3'
import { database } from '#platform'
import type { Database } from './platform-types'
import { sourceUuid, type ImportedLesson } from '../../shared/calendar'
import { timetableStatus } from '../../shared/timetable-status'
import type { TeacherQr } from '../../shared/teacher-qr'

/** Pair the teacher account and persist only the material needed to resume its device session. */
export async function pairTeacherDevice(
  event: H3Event,
  email: string,
  input: Record<string, any>,
  portal: string,
  qr?: TeacherQr
) {
  const db = await database(event)
  await limit(event, 'prof-device:' + email, 10, 600000)
  const result = await withTeacherDeviceLease(event, db, email, portal, () =>
    authenticateTeacher(event, db, email, input, portal, qr))
  if ('challenge' in result || result.linked) {
    return result
  }
  const { session, prior, feed, identity } = result
  // Pairing remains valid when the school's calendar export is disabled or unavailable.
  if (feed) {
    try {
      const entries = await readTeacherFeed(event, feed.href)
      const url = await sealFeed(event, email, feed.href)
      const changed = await applyTeacherFeed(event, email, entries, { identity, portal })
      await db.run(
        'UPDATE teacher_links SET url=?,last_refresh=? WHERE email=? AND portal=?',
        url,
        Date.now(),
        email,
        portal
      )
      return {
        linked: true,
        label: session.user.name,
        portal,
        changed
      }
    }
    catch {
      /* Read the native timetable when the iCal export is unavailable. */
    }
  }
  try {
    const changed = prior?.url
      ? await syncFeed(event, email, prior.url, { identity, portal })
      : await importDeviceTimetable(event, email, { identity, portal }, session)
    await db.run(
      'UPDATE teacher_links SET last_refresh=? WHERE email=? AND portal=?',
      Date.now(),
      email,
      portal
    )
    return {
      linked: true,
      label: session.user.name,
      portal,
      changed
    }
  }
  catch {
    return {
      linked: true,
      label: session.user.name,
      portal,
      notice: 'Compte relié. Actualisez la liste des cours pour reprendre l’import.'
    }
  }
}

// Keep timetable downloads outside the device lease. They cannot rotate the token.
async function authenticateTeacher(
  event: H3Event, db: Database, email: string, input: Record<string, any>, portal: string, qr?: TeacherQr
) {
  await db.run('DELETE FROM teacher_challenges WHERE expires<=?', Date.now())
  const [prior] = await db.rows<DeviceSchool>(
    'SELECT * FROM teacher_links WHERE email=? AND portal=?',
    email,
    portal
  )
  let signed: {
    refresh: RefreshInformation
    session: SessionHandle
    deviceUUID: string
  }
  try {
    if (input.action === 'devicePin') {
      if (!/^\d{4,6}$/.test(input.pin) || typeof input.challenge !== 'string') {
        problem(400, 'Saisissez le PIN de sécurité PRONOTE.')
      }
      const { step, renewal } = await takeTeacherChallenge(event, db, portal, input.challenge, prior?.device)
      const { sdk, session } = await pronoteClient(portal)
      Object.assign(session, { information: step.information, instance: step.instance })
      const finish = () => finishTeacherSecurity(session, step.modal, step.deviceUUID, input.pin)
      if (renewal && prior?.device) {
        const device = await rotateTeacherToken(event, db, email, portal, prior.device, session, finish)
        rememberTeacherSession(email, portal, device, { sdk, session })
        return { linked: true as const, portal, label: prior.label, notice: 'Connexion à PRONOTE confirmée.' }
      }
      signed = { session, refresh: await finish(), deviceUUID: step.deviceUUID }
    }
    else {
      if (
        (qr
          ? !/^\d{4}$/.test(input.code)
          : !(
              typeof input.username === 'string'
              && input.username.trim().length <= 256
              && input.username.trim()
              && typeof input.password === 'string'
              && input.password.length
              && input.password.length <= 1024
            ))
      ) {
        problem(400, qr ? 'Saisissez les quatre chiffres du QR.' : 'Saisissez vos identifiants PRONOTE.')
      }
      const { sdk, session } = await pronoteClient(portal)
      const previous
        = prior?.device
          && (JSON.parse(
            await unseal(event, 'prof-device', deviceStorageOwner(email, portal), prior.device)
          ) as DeviceCredentials)
      const deviceUUID = previous ? previous.deviceUUID : crypto.randomUUID()
      try {
        const options = { deviceUUID, navigatorIdentifier: previous ? previous.refresh.navigatorIdentifier : undefined }
        const refresh = qr
          ? await sdk.loginQrCode(session, { ...options, qr, pin: input.code })
          : await sdk.loginCredentials(session, {
              ...options,
              url: portal,
              kind: sdk.AccountKind.TEACHER,
              username: input.username.trim(),
              password: input.password
            })
        signed = { session, refresh, deviceUUID }
      }
      catch (e) {
        if (!(e instanceof sdk.SecurityError)) {
          throw e
        }
        const prompt = await teacherSecurityStep(event, db, portal, session, e.handle, deviceUUID)
        if (prompt) {
          return prompt
        }
        signed = { session, refresh: await finishTeacherSecurity(session, e.handle, deviceUUID), deviceUUID }
      }
    }
  }
  catch (e) {
    if (e && typeof e === 'object' && 'statusCode' in e) {
      throw e
    }
    const sdk = await import('@cafe-latte/pawnote')
    propagateRateLimit(e, sdk)
    if (e instanceof sdk.BadCredentialsError) {
      problem(409, qr
        ? 'PRONOTE a refusé le QR ou son code temporaire. Générez un nouveau QR depuis votre Espace Professeurs.'
        : 'PRONOTE a refusé ces identifiants. Utilisez ceux du Client PRONOTE en mode Enseignant ou générez un QR depuis votre ENT.')
    }
    if (e instanceof sdk.AccountDisabledError || e instanceof sdk.AccessDeniedError) {
      problem(403, 'PRONOTE refuse l’accès à l’Espace Professeurs pour ce compte. Vérifiez vos droits auprès de l’établissement.')
    }
    if (e instanceof sdk.BusyPageError || e instanceof sdk.PageUnavailableError
      || e instanceof TypeError || (e instanceof Error && e.name === 'TimeoutError')) {
      problem(502, 'Le portail professeur est indisponible. Vérifiez son adresse et réessayez.')
    }
    problem(502, 'PRONOTE n’a pas pu terminer la connexion. Réessayez dans quelques instants.')
  }
  const { session, refresh, deviceUUID } = signed
  if (
    refresh.kind !== 8
    || session.information.accountKind !== 8
    || !session.user.id
    || !session.user.name
    || !refresh.username || !refresh.token
  ) {
    problem(409, 'Le compte professeur n’a pas pu être vérifié.')
  }
  const nativeId = await sign(event, 'prof-login:' + JSON.stringify([portal, refresh.username]))
  const sealed = await seal(
    event,
    'prof-device',
    deviceStorageOwner(email, portal),
    JSON.stringify({ deviceUUID, refresh } satisfies DeviceCredentials)
  )
  const sdk = await import('@cafe-latte/pawnote')
  const feed = await sdk.teacherCalendarURL(session).catch(() => null)
  if (prior && prior.native_id !== nativeId) {
    const stored: DeviceCredentials | undefined = prior.device
      ? JSON.parse(await unseal(event, 'prof-device', deviceStorageOwner(email, portal), prior.device))
      : undefined
    const matches = stored?.refresh.username === refresh.username
      || (feed && await sameTeacherExport(event, email, { label: prior.label || '', url: prior.url }, session.user.name, feed))
    if (!matches) {
      problem(
        409,
        'Un autre compte est déjà associé à cet établissement. Vérifiez le compte ou dissociez-le avant de continuer.'
      )
    }
  }
  const identity = prior?.identity || nativeId
  await db.run(
    'INSERT INTO teacher_links(email,portal,identity,label,native_id,device) VALUES(?,?,?,?,?,?) ON CONFLICT DO NOTHING',
    email,
    portal,
    identity,
    session.user.name,
    nativeId,
    sealed
  )
  const update = await db.rows(
    'UPDATE OR IGNORE teacher_links SET native_id=?,device=?,device_rejected=0,label=? WHERE email=? AND portal=? AND identity=? AND native_id IS ? RETURNING identity',
    nativeId,
    sealed,
    session.user.name,
    email,
    portal,
    identity,
    prior ? prior.native_id : nativeId
  )
  if (!update.length) {
    problem(409, 'Ce professeur est déjà associé à un autre carnet.')
  }
  await db.run('DELETE FROM teacher_challenges WHERE portal=? AND owner IN (SELECT digest FROM sessions WHERE email=?)', portal, email)
  rememberTeacherSession(email, portal, sealed, { sdk, session })
  return { session, prior, feed, identity }
}

/** Import four weeks of the native timetable when the school's calendar export is unavailable. */
export async function importDeviceTimetable(
  event: H3Event,
  email: string,
  school: {
    identity: string
    portal: string
  },
  session: SessionHandle
) {
  const { teacherTimetableFromWeek, translateToWeekNumber } = await import('@cafe-latte/pawnote')
  const zone = instanceConfig(event).calendar.timezone
  const today = Temporal.Now.plainDateISO(zone),
    monday = today.subtract({ days: today.dayOfWeek - 1 })
  const number = translateToWeekNumber(
    new Date(monday.toString() + 'T12:00:00'),
    session.instance.firstMonday
  )
  const entries: ImportedLesson[] = []
  // The SDK decodes school wall times as dates in the host timezone.
  const instant = (d: Date) =>
    Temporal.ZonedDateTime.from({
      timeZone: zone,
      year: d.getFullYear(),
      month: d.getMonth() + 1,
      day: d.getDate(),
      hour: d.getHours(),
      minute: d.getMinutes()
    })
      .toInstant()
      .toString({ fractionalSecondDigits: 3 })
  for (const offset of [-1, 0, 1, 2]) {
    if (number + offset < 1 || number + offset > 53) {
      continue
    }
    const table = await teacherTimetableFromWeek(session, number + offset)
    for (const c of table.classes) {
      if (c.is !== 'lesson') {
        continue
      }
      const start = instant(c.startDate),
        end = instant(c.endDate),
        sourceId = JSON.stringify([c.id, start])
      entries.push({
        id: await sourceUuid(sourceId),
        data: {
          kind: 'lesson',
          title: c.subject?.name || 'Cours',
          start,
          end,
          sourceId,
          group: c.groupNames.join(', '),
          location: c.classrooms.join(', '),
          ...timetableStatus(c.status, c.canceled)
        }
      })
    }
  }
  return applyTeacherFeed(event, email, entries, school, false, {
    from: monday.subtract({ weeks: 1 }).toZonedDateTime(zone).epochMilliseconds,
    until: monday.add({ weeks: 3 }).toZonedDateTime(zone).epochMilliseconds - 1
  })
}
