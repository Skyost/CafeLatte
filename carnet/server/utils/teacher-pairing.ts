import type { RefreshInformation, SecurityModal, SessionHandle } from '@blockshub/pawnote-lts'
import { Temporal } from '@js-temporal/polyfill'
import type { H3Event } from 'h3'
import { database } from '#platform'
import { sourceUuid, type ImportedLesson } from '../../shared/calendar'
import { timetableStatus } from '../../shared/timetable-status'
import type { TeacherQr } from '../../shared/teacher-qr'

// Linking a teacher account through PRONOTE's mobile device login, with its security PIN when asked.
type Step = {
  information: SessionHandle['information']
  instance: SessionHandle['instance']
  modal: SecurityModal
  deviceUUID: string
}

function deviceLabel(uuid: string) {
  return 'Café Latte ' + uuid.slice(0, 6)
}

async function finishSecurity(portal: string, step: Step, pin?: string) {
  const { sdk, session } = await pronoteClient(portal)
  Object.assign(session, { information: step.information, instance: step.instance })
  if (step.modal.shouldEnterPIN && (!pin || !(await sdk.securityCheckPIN(session, pin)))) {
    problem(403, 'PIN de sécurité refusé. Recommencez la connexion.')
  }
  const deviceName = deviceLabel(step.deviceUUID)
  // PRONOTE's PIN challenge also asks whether to remember this device.
  const remember = step.modal.shouldEnterPIN || step.modal.shouldEnterSource
  if (remember) {
    await sdk.securitySource(session, deviceName)
  }
  await sdk.securitySave(session, step.modal, {
    ...(step.modal.shouldEnterPIN && { pin }),
    ...(remember && { deviceName })
  })
  const { authentication, identity, initialUsername } = step.modal.context
  const refresh = await sdk.finishLoginManually(session, authentication, identity, initialUsername)
  return { refresh, session, deviceUUID: step.deviceUUID }
}

/** Pair the teacher account and persist only the material needed to resume its device session. */
export async function pairTeacherDevice(
  event: H3Event,
  email: string,
  input: Record<string, any>,
  portal: string,
  qr?: TeacherQr
) {
  const db = await database(event),
    owner = await digest(tokenFor(event))
  await limit(event, 'prof-device:' + email, 10, 600000)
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
      const [row] = await db.rows<{ payload: string }>(
        'DELETE FROM teacher_challenges WHERE owner=? AND id=? AND portal=? AND expires>? RETURNING payload',
        owner,
        input.challenge,
        portal,
        Date.now()
      )
      if (!row) {
        problem(409, 'La demande a expiré. Recommencez la connexion.')
      }
      const serialized = await unseal(event, 'prof-challenge', owner, row.payload)
      const step = JSON.parse(serialized) as Step
      // Dates inside the SDK instance describe school weeks and grading periods.
      step.instance = JSON.parse(JSON.stringify(step.instance), (_, v) =>
        typeof v === 'string' && /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$/.test(v) ? new Date(v) : v
      )
      signed = await finishSecurity(portal, step, input.pin)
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
        const options = { deviceUUID, navigatorIdentifier: 'Café Latte' }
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
        const modal = e.handle
        if (
          modal.shouldCustomPassword
          || modal.shouldCustomDoubleAuth
          || (!modal.shouldEnterSource && !modal.shouldEnterPIN)
        ) {
          problem(
            409,
            'Terminez la configuration de sécurité dans votre Espace Professeurs puis recommencez.'
          )
        }
        const step = {
          information: session.information,
          instance: session.instance,
          modal,
          deviceUUID
        }
        if (modal.shouldEnterPIN) {
          const id = crypto.randomUUID()
          await db.run(
            'INSERT OR REPLACE INTO teacher_challenges(owner,id,portal,payload,expires) VALUES(?,?,?,?,?)',
            owner,
            id,
            portal,
            await seal(event, 'prof-challenge', owner, JSON.stringify(step)),
            Date.now() + instanceConfig(event).durations.teacherPinMinutes * 60_000
          )
          return { challenge: id, portal }
        }
        signed = await finishSecurity(portal, step)
      }
    }
  }
  catch (e) {
    if (e && typeof e === 'object' && 'statusCode' in e) {
      throw e
    }
    const sdk = await import('../pronote/pawnote')
    propagateRateLimit(e, sdk)
    if (e instanceof sdk.BusyPageError || e instanceof sdk.PageUnavailableError
      || e instanceof TypeError || (e instanceof Error && e.name === 'TimeoutError')) {
      problem(502, 'Le portail professeur est indisponible. Vérifiez son adresse et réessayez.')
    }
    problem(
      409,
      'PRONOTE n’a pas confirmé la connexion. Vérifiez vos identifiants ou générez un nouveau QR professeur.'
    )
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
  const { teacherCalendarURL } = await import('../pronote/pawnote')
  const feed = await teacherCalendarURL(session).catch(() => null)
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
    'UPDATE OR IGNORE teacher_links SET native_id=?,device=?,label=? WHERE email=? AND portal=? AND identity=? AND native_id IS ? RETURNING identity',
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
  const { timetableFromWeek, translateToWeekNumber } = await import('../pronote/pawnote')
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
    const table = await timetableFromWeek(session, number + offset)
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
