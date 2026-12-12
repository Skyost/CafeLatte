import type { SecurityModal, SessionHandle } from '@blockshub/pawnote-lts'
import type { H3Event } from 'h3'
import type { Database } from './platform-types'

/** Encrypted state needed to continue the exact PRONOTE session that requested a PIN. */
type Step = {
  information: SessionHandle['information']
  instance: SessionHandle['instance']
  modal: SecurityModal
  deviceUUID: string
}

/** Advertising a PIN prompt is only safe for the session and device that started it. */
export async function pendingTeacherPins(event: H3Event, db: Database) {
  return db.rows<{ portal: string, id: string, device_version: string }>(
    'SELECT portal,id,device_version FROM teacher_challenges WHERE owner=? AND expires>? AND device_version IS NOT NULL',
    await digest(tokenFor(event)), Date.now()
  )
}

/** Preserve the same security checks on first pairing and on a token renewal. */
export async function teacherSecurityStep(
  event: H3Event, db: Database, portal: string, session: SessionHandle,
  modal: SecurityModal, deviceUUID: string, deviceVersion?: string
) {
  if (modal.shouldCustomPassword || modal.shouldCustomDoubleAuth || (!modal.shouldEnterSource && !modal.shouldEnterPIN)) {
    problem(409, 'Terminez la configuration de sécurité dans votre Espace Professeurs puis recommencez.')
  }
  if (!modal.shouldEnterPIN) {
    return
  }
  // Scheduled calendar imports have no interactive notebook session.
  const token = event.node && tokenFor(event)
  if (!token) {
    problem(409, 'Ouvrez le carnet pour confirmer le PIN de sécurité PRONOTE.')
  }
  const owner = await digest(token)
  const id = crypto.randomUUID()
  const step: Step = { information: session.information, instance: session.instance, modal, deviceUUID }
  await db.run(
    `INSERT INTO teacher_challenges(owner,id,portal,payload,expires,device_version)
     SELECT ?,?,?,?,?,? WHERE EXISTS(SELECT 1 FROM sessions WHERE digest=?)
     ON CONFLICT(owner,portal) DO UPDATE SET id=excluded.id,payload=excluded.payload,
       expires=excluded.expires,device_version=excluded.device_version`,
    owner, id, portal, await seal(event, 'prof-challenge', owner, JSON.stringify(step)),
    Date.now() + instanceConfig(event).durations.teacherPinMinutes * 60_000, deviceVersion ?? null, owner
  )
  return { challenge: id, portal }
}

/** Consume a PIN prompt once, rejecting renewals superseded by a new link or an unlink. */
export async function takeTeacherChallenge(event: H3Event, db: Database, portal: string, challenge: string, device?: string | null) {
  const owner = await digest(tokenFor(event))
  const [row] = await db.rows<{ payload: string, device_version: string | null }>(
    'DELETE FROM teacher_challenges WHERE owner=? AND id=? AND portal=? AND expires>? RETURNING payload,device_version',
    owner, challenge, portal, Date.now()
  )
  if (!row || (row.device_version && (!device || row.device_version !== await digest(device)))) {
    problem(409, 'La demande a expiré. Recommencez la connexion.')
  }
  const step: Step = JSON.parse(await unseal(event, 'prof-challenge', owner, row.payload))
  // Only the SDK's calendar metadata needs date revival. Tokens and identifiers remain strings.
  step.instance = JSON.parse(JSON.stringify(step.instance), (_, value) =>
    typeof value === 'string' && /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$/.test(value) ? new Date(value) : value
  )
  return { step, renewal: !!row.device_version }
}

/** Remember the device only after PRONOTE accepts every required check. */
export async function finishTeacherSecurity(session: SessionHandle, modal: SecurityModal, deviceUUID: string, pin?: string) {
  const sdk = await import('../pronote/pawnote')
  if (modal.shouldEnterPIN && (!pin || !(await sdk.securityCheckPIN(session, pin)))) {
    problem(403, 'PIN de sécurité refusé. Recommencez la connexion.')
  }
  const deviceName = 'Café Latte ' + deviceUUID.slice(0, 6)
  await sdk.securitySource(session, deviceName)
  await sdk.securitySave(session, modal, {
    ...(modal.shouldEnterPIN && { pin }),
    deviceName
  })
  const { authentication, identity, initialUsername } = modal.context
  return sdk.finishLoginManually(session, authentication, identity, initialUsername)
}
