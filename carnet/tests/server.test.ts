import test from 'node:test'
import assert from 'node:assert/strict'
import { createHash, createHmac, randomBytes, randomUUID } from 'node:crypto'
import { spawn } from 'node:child_process'
import { createServer } from 'node:net'
import { DatabaseSync } from 'node:sqlite'
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises'
import { readdirSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { once } from 'node:events'
import { setTimeout as delay } from 'node:timers/promises'
import { SMTPServer } from 'smtp-server'
import { revisions } from '../server/database/schema.ts'

for (const paid of [false, true]) {
  test(
    'Parcours API avec SMTP local, abonnement ' + (paid ? 'RevenueCat simulé' : 'gratuit'),
    { timeout: 30000 },
    async (t) => {
      const messages: string[] = []
      const mail = new SMTPServer({
        disabledCommands: ['AUTH', 'STARTTLS'],
        authOptional: true,
        onRcptTo(address, _session, done) {
          done(address.address === 'refus@example.invalid' ? new Error('Rejected by test relay') : undefined)
        },
        onData(stream, _session, done) {
          const pieces: Buffer[] = []
          stream.on('data', chunk => pieces.push(chunk))
          stream.on('end', () => {
            messages.push(Buffer.concat(pieces).toString())
            done()
          })
        }
      })
      await new Promise<void>(resolve => mail.listen(0, '127.0.0.1', resolve))
      t.after(() => mail.close())
      const smtpPort = (mail.server.address() as { port: number }).port
      const probe = createServer().listen(0, '127.0.0.1')
      await once(probe, 'listening')
      const port = (probe.address() as { port: number }).port
      await new Promise<void>(resolve => probe.close(() => resolve()))
      const dir = await mkdtemp(join(tmpdir(), 'cafe-latte-api-'))
      const statusFile = join(dir, 'revenuecat-status')
      await writeFile(statusFile, 'inactive')
      const appOrigin = 'http://127.0.0.1:' + port
      const secret = randomBytes(32).toString('hex')
      const child = spawn(
        process.execPath,
        ['--import', './tests/fixtures/providers.ts', '.output/server/index.mjs'],
        {
          env: {
            ...process.env,
            HOST: '127.0.0.1',
            PORT: String(port),
            CAFELATTE_PUBLIC_ORIGIN: appOrigin,
            CAFELATTE_SENTRY_DSN: '',
            CAFELATTE_LOGIN_CODE_MINUTES: '4',
            CAFELATTE_REMEMBERED_WEB_SESSION_DAYS: paid ? '12' : '0',
            CAFELATTE_REVENUECAT_SECRET_KEY: 'sk_fixture',
            CAFELATTE_REVENUECAT_PROJECT_ID: 'proj_fixture',
            CAFELATTE_BILLING_DISPLAY_PRICE: '2,75 €',
            CAFELATTE_BILLING_DISPLAY_PERIOD: 'par mois',
            CAFELATTE_BILLING_ANNUAL_PRICE: '27,50 €',
            CAFELATTE_REVENUECAT_WEB_KEY: 'rcb_fixture',
            CAFELATTE_BILLING_MODE: paid ? 'revenuecat' : 'free',
            CAFELATTE_BILLING_EXEMPT_EMAILS: ' Offert@Example.invalid ,enseignant+externe@example.invalid',
            MOCK_STATUS: statusFile,
            CAFELATTE_PRONOTE_HOSTS: 'school.example.invalid',
            CAFELATTE_CALENDAR_CRON_SECRET: 'test-clock-'.repeat(5),
            CAFELATTE_SECRET: secret,
            CAFELATTE_ALLOWED_EMAILS: paid ? '' : ' Enseignant@Example.invalid ,collegue@example.invalid,refus@example.invalid',
            CAFELATTE_SQLITE_PATH: join(dir, 'db'),
            CAFELATTE_MAIL_FROM: 'test@example.invalid',
            CAFELATTE_MAIL_DRIVER: 'smtp',
            CAFELATTE_SMTP_URL: 'smtp://127.0.0.1:' + smtpPort
          },
          stdio: ['ignore', 'pipe', 'pipe']
        }
      )
      let log = ''
      child.stdout.on('data', b => (log += b))
      child.stderr.on('data', b => (log += b))
      t.after(async () => {
        if (child.exitCode === null) {
          const end = once(child, 'exit')
          child.kill()
          await end
        }
        await rm(dir, { recursive: true, force: true })
      })
      const base = 'http://127.0.0.1:' + port + '/api/'
      for (let i = 0; i < 100; i++) {
        try {
          if ((await fetch(base + 'auth/me')).status === 401) {
            break
          }
        }
        catch {
          // The server may not be listening yet. Retry until it responds.
        }
        if (child.exitCode !== null || i === 99) {
          assert.fail('Construire avec pnpm build avant ce test. ' + log)
        }
        await delay(50)
      }
      function api(path: string, method = 'GET', body?: unknown, headers: Record<string, string> = {}) {
        return fetch(base + path, {
          method,
          headers: {
            ...(body ? { 'Content-Type': 'application/json' } : {}),
            ...headers
          },
          ...(body ? { body: JSON.stringify(body) } : {})
        })
      }
      const instance = await (await api('instance')).json()
      assert.equal(instance.emailLogin, true)
      assert.equal(instance.emailLoginRestricted, !paid)
      assert.equal(instance.privacy.diagnostics, false)
      assert.equal(instance.durations.loginCodeMinutes, 4)
      assert.equal(instance.turnstileSiteKey, null)
      assert.deepEqual(Object.keys(instance).sort(), ['annualReset', 'durations', 'emailLogin', 'emailLoginRestricted', 'offer', 'operator', 'privacy', 'turnstileSiteKey'])
      assert.ok(!JSON.stringify(instance).includes('@example.invalid'))
      if (!paid) {
        await t.test('une adresse retirée ne reçoit plus de code et perd ses accès web et mobile', async () => {
          const email = 'enseignant+externe@example.invalid'
          const count = messages.length
          const response = await api('auth/request', 'POST', { email })
          assert.equal(response.status, 200)
          assert.deepEqual(await response.json(), { ok: true })
          assert.equal(messages.length, count)
          const db = new DatabaseSync(join(dir, 'db'))
          try {
            assert.equal(db.prepare('SELECT 1 FROM challenges WHERE email=?').get(email), undefined)
            // Unexpired credentials and a calendar left by a previously authorized account.
            const now = Date.now()
            const code = '123456'
            const mac = createHmac('sha256', secret).update(email + ':' + code).digest('hex')
            db.prepare('INSERT INTO challenges(email,digest,issued,expires) VALUES(?,?,?,?)').run(email, mac, now, now + 60_000)
            const token = randomBytes(32).toString('hex')
            db.prepare('INSERT INTO sessions VALUES(?,?,?)').run(createHash('sha256').update(token).digest('hex'), email, now + 60_000)
            db.prepare('INSERT INTO feeds(email,url) VALUES(?,?)').run(email, 'previously-linked-feed')
            for (const client of ['mobile', 'web']) {
              assert.equal((await api('auth/verify', 'POST', { email, code, client })).status, 401)
            }
            assert.equal((await api('auth/me', 'GET', undefined, { Cookie: 'cafe_session=' + token })).status, 401)
            assert.equal((await api('items', 'GET', undefined, { Authorization: 'Bearer ' + token })).status, 401)
            const cron = { Authorization: 'Bearer ' + 'test-clock-'.repeat(5) }
            assert.deepEqual(await (await api('maintenance/calendar', 'POST', {}, cron)).json(), { processed: 0, failed: 0 })
            assert.equal(db.prepare('SELECT 1 FROM calendar_attempts WHERE email=?').get(email), undefined)
          }
          finally { db.close() }
        })
      }
      const refusedEmail = 'refus@example.invalid'
      assert.equal((await api('auth/request', 'POST', { email: refusedEmail })).status, 503)
      const reader = new DatabaseSync(join(dir, 'db'), { readOnly: true })
      try {
        assert.equal(reader.prepare('SELECT 1 FROM challenges WHERE email=?').get(refusedEmail), undefined)
      }
      finally {
        reader.close()
      }
      assert.deepEqual(instance.offer, {
        mode: paid ? 'revenuecat' : 'free',
        available: true,
        amount: paid ? '2,75 €' : null,
        period: paid ? 'par mois' : null,
        ...(paid && { annualAmount: '27,50 €' })
      })
      async function login(email: string, mobile: boolean, rememberMe?: boolean) {
        const req = await api('auth/request', 'POST', { email })
        assert.equal(req.status, 200, await req.text())
        const db = new DatabaseSync(join(dir, 'db'))
        try {
          const challenge = db.prepare('SELECT expires-issued AS lifetime FROM challenges WHERE email=?').get(email)
          assert.equal(challenge?.lifetime, instance.durations.loginCodeMinutes * 60_000)
        }
        finally {
          db.close()
        }
        const code = messages
          .at(-1)!
          .replace(/=\r?\n/g, '')
          .match(/^(\d{6})\r?$/m)?.[1]
        assert.ok(code, 'Code reçu par SMTP')
        const before = Date.now()
        const response = await api('auth/verify', 'POST', { email, code, client: mobile ? 'mobile' : 'web', rememberMe })
        const after = Date.now()
        assert.equal(response.status, 200)
        const data = await response.json()
        assert.equal(data.email, email)
        assert.equal((await api('auth/verify', 'POST', { email, code })).status, 401)
        const expectedDays = mobile ? instance.durations.mobileSessionDays : paid && rememberMe && 12
        const maxAge = expectedDays ? expectedDays * 86400 : instance.durations.webSessionHours * 3600
        const cookie = response.headers.get('set-cookie')?.split(';')[0]
        const token = mobile ? data.token : cookie?.split('=')[1]
        const sessions = new DatabaseSync(join(dir, 'db'), { readOnly: true })
        try {
          const row = sessions.prepare('SELECT expires FROM sessions WHERE digest=?').get(createHash('sha256').update(token).digest('hex'))
          assert.ok(row && Number(row.expires) >= before + maxAge * 1000 && Number(row.expires) <= after + maxAge * 1000)
        }
        finally { sessions.close() }
        if (mobile) {
          assert.equal(cookie, undefined)
          return { Authorization: 'Bearer ' + data.token } as Record<string, string>
        }
        assert.equal(data.token, undefined)
        assert.match(response.headers.get('set-cookie')!, /HttpOnly/i)
        assert.ok(response.headers.get('set-cookie')!.includes('Max-Age=' + maxAge + ';'))
        return { Cookie: cookie! } as Record<string, string>
      }
      const teacher = await login('enseignant@example.invalid', false),
        second = await login('collegue@example.invalid', true, true)
      const personal = await login('enseignant@example.invalid', false, true)
      assert.equal((await api('auth/me', 'GET', undefined, personal)).status, 200)
      assert.equal((await api('auth/logout', 'POST', {}, personal)).status, 200)
      assert.equal((await api('auth/me', 'GET', undefined, personal)).status, 401)
      const path = 'items/' + randomUUID(),
        create = {
          baseRevision: 0,
          deleted: false,
          data: {
            kind: 'note',
            title: 'Photocopies'
          }
        }
      if (paid) {
        await t.test('le compte dispensé synchronise sans achat même si RevenueCat est indisponible', async () => {
          const email = 'offert@example.invalid'
          const auth = await login(email, true)
          await writeFile(statusFile, 'offline')
          try {
            const expected = { enabled: false, active: true, exempt: true }
            assert.deepEqual(await (await api('billing', 'GET', undefined, auth)).json(), expected)
            assert.deepEqual(await (await api('billing/refresh', 'POST', {}, auth)).json(), expected)
            assert.equal((await api(path, 'PUT', create, auth)).status, 200)
            const items = await (await api('items', 'GET', undefined, auth)).json()
            assert.equal(items.items[0].data.title, create.data.title)
            for (const route of ['billing/checkout', 'billing/portal']) {
              assert.equal((await api(route, 'POST', {}, auth)).status, 409)
            }
            const db = new DatabaseSync(join(dir, 'db'), { readOnly: true })
            try {
              assert.equal(db.prepare('SELECT 1 FROM revenuecat_accounts WHERE email=?').get(email), undefined)
            }
            finally { db.close() }
          }
          finally { await writeFile(statusFile, 'inactive') }
        })
      }
      if (paid) {
        assert.equal((await api(path, 'PUT', create, teacher)).status, 402)
        assert.equal((await api('calendar', 'PUT', { id: null, kinds: ['lesson'] }, teacher)).status, 402)
        const checkout = await (await api('billing/checkout', 'POST', {}, teacher)).json()
        assert.match(checkout.appUserId, /^[a-f0-9-]{36}$/)
        assert.equal(checkout.webKey, 'rcb_fixture')
        assert.deepEqual(await (await api('billing/checkout', 'POST', {}, teacher)).json(), checkout)
        assert.notEqual((await (await api('billing', 'GET', undefined, second)).json()).appUserId, checkout.appUserId)
        for (const state of ['expired', 'sandbox', 'other']) {
          await writeFile(statusFile, state)
          assert.equal((await (await api('billing/refresh', 'POST', {}, teacher)).json()).active, false)
        }
        for (const state of ['offline', 'redirect']) {
          await writeFile(statusFile, state)
          assert.equal((await api('billing/refresh', 'POST', {}, teacher)).status, 503)
        }
        await writeFile(statusFile, 'active')
        assert.equal((await (await api('billing/refresh', 'POST', {}, teacher)).json()).active, true)
        assert.equal((await api('billing/checkout', 'POST', {}, teacher)).status, 409)
        assert.equal(
          (await (await api('billing/portal', 'POST', {}, teacher)).json()).url,
          'https://billing.example.invalid/manage'
        )
      }
      if (!paid) {
        // Opening the carnet reads the journal while another client can be importing the timetable.
        const db = new DatabaseSync(join(dir, 'db'))
        try {
          db.prepare('INSERT INTO journal_runs VALUES(?,?,?)').run('enseignant@example.invalid', 'fixture', Date.now() + 60_000)
          assert.equal((await api('integrations/journal/sync', 'POST', {}, teacher)).status, 200)
          const refresh = await api('integrations/pronote/refresh', 'POST', {}, teacher)
          assert.equal(refresh.status, 409)
          assert.equal((await refresh.json()).data.code, 'journal_busy')
        }
        finally {
          db.prepare('DELETE FROM journal_runs WHERE nonce=?').run('fixture')
          db.close()
        }
        const bytes = Buffer.alloc(204800, 42).toString('base64')
        const first = await api('files', 'POST', { bytes }, teacher)
        assert.equal(first.status, 200)
        const { id } = await first.json()
        assert.match(id, /^[a-f0-9]{64}$/)
        assert.equal((await (await api('files', 'POST', { bytes }, teacher)).json()).id, id)
        assert.equal((await (await api('files/' + id, 'GET', undefined, teacher)).json()).bytes, bytes)
        assert.equal((await api('files/' + id, 'GET', undefined, second)).status, 404)
        // Attachments live beside the database, outside of its rows.
        const stored = readdirSync(join(dir, 'files'), { recursive: true }).map(String)
        assert.equal(stored.filter(path => path.includes(id + '/') && !path.endsWith('.tmp')).length, 1)
        const fileItem = 'items/' + randomUUID()
        const draft = {
          baseRevision: 0,
          deleted: false,
          data: {
            kind: 'lesson',
            title: 'Cours avec pièce jointe',
            start: '2026-11-23T09:00:00Z',
            attachments: [{ label: 'Fiche.pdf', fileId: id }]
          }
        }
        assert.equal((await api(fileItem, 'PUT', draft, second)).status, 400)
        assert.equal((await api(fileItem, 'PUT', draft, teacher)).status, 200)
      }
      assert.equal(
        (await api(path, 'PUT', create, { ...teacher, 'X-Cafe-Account': 'collegue@example.invalid' })).status,
        401
      )
      assert.equal((await api(path, 'PUT', create, teacher)).status, 200)
      assert.equal((await (await api(path, 'PUT', create, teacher)).json()).item.revision, 1)
      assert.deepEqual((await (await api('items', 'GET', undefined, second)).json()).items, [])
      assert.equal(
        (await api(path, 'PUT', {
          ...create,
          data: {
            kind: 'note',
            title: 'Périmé'
          }
        }, teacher)).status,
        409
      )
      const delta = async (after: number) => (await api('items?after=' + after, 'GET', undefined, teacher)).json()
      const initial = await delta(0)
      assert.deepEqual((await delta(initial.cursor)).items, [])
      assert.equal((await api('maintenance/calendar', 'POST', {}, teacher)).status, 403)
      const cron = { Authorization: 'Bearer ' + 'test-clock-'.repeat(5) }
      assert.deepEqual(await (await api('maintenance/calendar', 'POST', {}, cron)).json(), { processed: 0, failed: 0 })
      assert.equal(
        (await api(path, 'PUT', { ...create, baseRevision: 1, deleted: true }, teacher)).status,
        200
      )
      const changes = (await delta(initial.cursor)).items
      assert.equal(changes.length, 1)
      assert.equal(changes[0].deleted, true)
      assert.equal('items/' + changes[0].id, path)
      assert.equal((await (await api('items', 'GET', undefined, teacher)).json()).items.find((row: {
        id: string
      }) => path === 'items/' + row.id)?.deleted, true)
      assert.equal(
        (await api('integrations/pronote', 'POST', { url: 'https://example.invalid/cal' }, teacher)).status,
        400
      )
      assert.equal(
        (await api('auth/logout', 'POST', {}, { ...teacher, Origin: 'https://other.example.invalid' }))
          .status,
        403
      )
      assert.equal(
        (
          await (
            await api(
              'integrations/pronote',
              'POST',
              { url: 'https://school.example.invalid/calendar.ics' },
              teacher
            )
          ).json()
        ).changed,
        1
      )
      {
        const db = new DatabaseSync(join(dir, 'db'))
        db.prepare('UPDATE feeds SET last_refresh=0').run()
        db.close()
        assert.equal((await (await api('maintenance/calendar', 'POST', {}, cron)).json()).processed, 1)
        assert.equal((await (await api('maintenance/calendar', 'POST', {}, cron)).json()).processed, 0)
      }
      if (!paid) {
        await t.test('une séance disparue est masquée sans effacement, sauf préparation personnelle', async () => {
          const refresh = async (feed: string) => {
            const response = await api('integrations/pronote', 'POST', { url: 'https://school.example.invalid/' + feed + '.ics' }, teacher)
            assert.equal(response.status, 200)
            return (await response.json()).changed
          }
          const get = async () => (await (await api('items', 'GET', undefined, teacher)).json()).items
            .find((row: { data: { title: string } }) => row.data.title === 'Fractions')
          const initial = await get()
          assert.equal(await refresh('missing'), 1)
          const absent = await get()
          assert.equal(absent.data.sourceStatus, 'absent')
          assert.equal(absent.data.hiddenByAbsence, true)
          assert.equal(absent.deleted, false)
          assert.equal(await refresh('missing'), 0)
          assert.equal(await refresh('calendar'), 1)
          const returned = await get()
          assert.equal(returned.id, initial.id)
          assert.equal(returned.data.hiddenByAbsence, undefined)
          await refresh('missing')
          const again = await get()
          const prepared = await api('items/' + again.id, 'PUT', {
            baseRevision: again.revision, deleted: false, data: { ...again.data, reminderMinutes: 0, hidden: true }
          }, teacher)
          assert.equal(prepared.status, 200)
          assert.equal((await get()).data.hiddenByAbsence, false)
          await refresh('calendar')
          assert.equal((await get()).data.hidden, true)
          await refresh('missing')
          assert.equal((await get()).data.hiddenByAbsence, false)
          await refresh('calendar')
        })
      }
      const lessons = (await (await api('items', 'GET', undefined, teacher)).json()).items
      assert.ok(lessons.some((i: {
        data: {
          title: string
        }
      }) => i.data.title === 'Fractions'))
      assert.equal((await api('integrations/pronote', 'DELETE', {}, teacher)).status, 200)
      const lesson = lessons.find((i: {
        data: {
          title: string
        }
      }) => i.data.title === 'Fractions')
      if (!paid) {
        await t.test('le compteur des publications détecte un changement de titre sans modification du texte', async () => {
          const db = new DatabaseSync(join(dir, 'db'))
          try {
            const data = {
              ...lesson.data,
              contentId: 'bloc',
              lessonTitle: 'Titre',
              content: 'Texte',
              contentOps: [{ insert: 'Texte\n' }]
            }
            db.prepare('UPDATE items SET revision=revision+1,data=? WHERE id=?').run(JSON.stringify(data), lesson.id)
            db.prepare(`INSERT INTO journal_links(email,item_id,field,base,observed,native_base) SELECT email,id,'content','Texte','Texte',? FROM items WHERE id=?`).run(
              JSON.stringify([{ id: 'bloc', title: 'Titre', ops: data.contentOps, attachments: [] }]), lesson.id)
            const pending = async () => (await (await api('integrations/journal/sync', 'POST', {}, teacher)).json()).pending
            assert.equal(await pending(), 0)
            db.prepare('UPDATE items SET revision=revision+1,data=? WHERE id=?').run(JSON.stringify({ ...data, lessonTitle: 'Autre titre' }), lesson.id)
            assert.equal(await pending(), 1)
            const path = 'integrations/journal/comparison/' + lesson.id
            assert.equal((await api(path, 'GET', undefined, second)).status, 404)
            const comparison = await (await api(path, 'GET', undefined, teacher)).json()
            assert.deepEqual(comparison.sections, [{
              field: 'content', conflict: false, differences: [{ label: 'Titre', local: 'Autre titre', remote: 'Titre' }]
            }])
            const restore = (auth = teacher) => api('integrations/journal/resolve', 'POST', { ...comparison, choice: 'restore' }, auth)
            assert.equal((await restore(second)).status, 404)
            // A timetable import is about to finish. Restoration waits without replaying the edit.
            db.prepare('INSERT INTO journal_runs VALUES(?,?,?)').run('enseignant@example.invalid', 'calendar', Date.now() + 300)
            assert.equal((await restore()).status, 200)
            assert.equal(db.prepare('SELECT 1 FROM journal_runs WHERE email=?').get('enseignant@example.invalid'), undefined)
            assert.equal((await restore()).status, 409)
            assert.equal(await pending(), 0)
            const saved = db.prepare('SELECT data FROM items WHERE id=?').get(lesson.id)!
            assert.equal(JSON.parse(String(saved.data)).lessonTitle, 'Titre')
            assert.equal(db.prepare('SELECT native_base IS NOT NULL AS tracked FROM journal_links WHERE item_id=?').get(lesson.id)!.tracked, 1)
          }
          finally { db.close() }
        })
        await t.test('rétablir les rubriques comparées conserve les préparatifs et refuse une version périmée', async () => {
          const id = randomUUID()
          const data = {
            kind: 'lesson', title: 'Mathématiques', start: '2026-12-08T15:07:00Z', group: '6e 2',
            lessonTitle: 'Concours Castor', content: 'Entraînement', homework: 'Exercice 1',
            todos: [{ id: 'papier', text: 'Photocopier', done: false }]
          }
          assert.equal((await api('items/' + id, 'PUT', { ...create, data }, teacher)).status, 200)
          const attachments = [{ label: 'Fiche', providerName: 'fiche.pdf' }]
          const blocks = [{ id: 'bloc', title: 'Fraction partage', ops: [{ insert: 'Proportions\n', attributes: { bold: true } }], attachments }]
          const homework = [{ id: 'devoir', text: 'Exercice 3', due: '15/12/2026', attachments }]
          const db = new DatabaseSync(join(dir, 'db'))
          try {
            const track = db.prepare(`INSERT INTO journal_links(email,item_id,field,base,observed,native_base,native_observed,conflict)
              SELECT email,id,?,'Avant',?,?,?,? FROM items WHERE id=?`)
            track.run('content', 'Proportions', '[]', JSON.stringify(blocks), 1, id)
            track.run('homework', 'Exercice 3', JSON.stringify(homework), JSON.stringify(homework), 0, id)
            const sync = async () => (await api('integrations/journal/sync', 'POST', {}, teacher)).json()
            const compare = async () => (await api('integrations/journal/comparison/' + id, 'GET', undefined, teacher)).json()
            const resolve = (version: object, choice: string) => api('integrations/journal/resolve', 'POST', { ...version, choice }, teacher)
            const read = () => JSON.parse(String(db.prepare('SELECT data FROM items WHERE id=?').get(id)!.data))
            assert.ok((await sync()).pendingItems.includes(id))
            const initial = await compare()
            assert.equal(initial.sections.length, 2)
            db.prepare('UPDATE journal_links SET native_observed=? WHERE item_id=? AND field=?')
              .run(JSON.stringify([{ ...blocks[0], title: 'Proportions' }]), id, 'content')
            assert.equal((await resolve(initial, 'restore')).status, 409)
            assert.deepEqual(read(), data)
            // A conflict-only choice must keep the independent homework draft.
            assert.equal((await resolve(await compare(), 'local')).status, 200)
            assert.ok((await sync()).pendingItems.includes(id))
            assert.equal(read().homework, data.homework)
            const reviewed = await compare()
            assert.equal(reviewed.sections.length, 2)
            assert.equal((await resolve(reviewed, 'remote')).status, 409)
            // A calendar refresh changed the lesson while the user was waiting for the lock.
            db.prepare('INSERT INTO journal_runs VALUES(?,?,?)').run('enseignant@example.invalid', 'calendar', Date.now() + 60_000)
            const waiting = resolve(reviewed, 'restore')
            await delay(50)
            db.prepare('UPDATE items SET revision=revision+1 WHERE id=?').run(id)
            db.prepare('DELETE FROM journal_runs WHERE nonce=?').run('calendar')
            const stale = await waiting
            assert.equal(stale.status, 409)
            assert.match((await stale.json()).data.message, /séance a changé/)
            assert.deepEqual(read(), data)
            assert.equal((await resolve(await compare(), 'restore')).status, 200)
            const saved = read()
            assert.equal(saved.lessonTitle, 'Proportions')
            assert.deepEqual(saved.contentOps, blocks[0].ops)
            assert.deepEqual(saved.attachments, attachments)
            assert.deepEqual(saved.assignments, homework)
            assert.deepEqual(saved.todos, data.todos)
            assert.equal(saved.start, data.start)
            assert.ok(!(await sync()).pendingItems.includes(id))
            assert.deepEqual((await compare()).sections, [])
          }
          finally { db.close() }
        })
      }
      if (!paid) {
        await t.test('un conflit PRONOTE est privé et seule la dernière version peut être acceptée', async () => {
          const email = 'enseignant@example.invalid'
          const id = randomUUID()
          const data = {
            kind: 'lesson',
            title: 'Géométrie',
            start: '2026-11-30T09:00:00Z',
            content: 'Préparation'
          }
          assert.equal((await api('items/' + id, 'PUT', { ...create, data }, teacher)).status, 200)
          const block = (text: string) => JSON.stringify([{ id: 'bloc', title: '', ops: [{ insert: text + '\n' }], attachments: [] }])
          const db = new DatabaseSync(join(dir, 'db'))
          try {
            db.prepare(`INSERT INTO journal_links(email,item_id,field,base,observed,native_base,native_observed,conflict)
            VALUES(?,?,'content','Avant','Droite',?,?,1)`).run(email, id, block('Avant'), block('Droite'))
            const conflicts = async (auth = teacher) =>
              (await (await api('integrations/journal/conflicts', 'GET', undefined, auth)).json()).conflicts
            assert.deepEqual(await conflicts(second), [])
            const [first] = await conflicts()
            assert.equal(first.remote.content, 'Droite')
            db.prepare('UPDATE journal_links SET native_observed=?,observed=? WHERE item_id=?').run(block('Segment'), 'Segment', id)
            const resolve = (conflict: object) => api('integrations/journal/resolve', 'POST', { ...conflict, choice: 'remote' }, teacher)
            assert.equal((await resolve(first)).status, 409)
            const [current] = await conflicts()
            assert.equal((await resolve(current)).status, 200)
            assert.deepEqual(await conflicts(), [])
            const items = (await (await api('items', 'GET', undefined, teacher)).json()).items
            assert.equal(items.find((item: {
              id: string
            }) => item.id === id).data.content, 'Segment')
            // A cached conflict must disappear when both complete versions have converged.
            db.prepare('UPDATE journal_links SET conflict=1,native_base=?,checked_revision=0 WHERE item_id=?').run(block('Avant'), id)
            const state = await (await api('integrations/journal/sync', 'POST', {}, teacher)).json()
            assert.equal(state.conflicts, 0)
            assert.ok(!state.pendingItems.includes(id))
            assert.deepEqual(await conflicts(), [])
          }
          finally { db.close() }
        })
      }
      if (!paid) {
        await t.test('le choix groupé ne tranche que les conflits confirmés, ensemble et pour un seul compte', async () => {
          const db = new DatabaseSync(join(dir, 'db'))
          const email = 'enseignant@example.invalid', other = 'collegue@example.invalid'
          const a = randomUUID(), b = randomUUID(), draft = randomUUID()
          const local = { kind: 'lesson', title: 'Maths', start: '2026-11-18T10:00:00Z', content: 'Local', homework: 'Préparer', todos: [{ id: 'todo', text: 'Imprimer', done: false }] }
          const read = async (auth = teacher) => (await api('integrations/journal/conflicts', 'GET', undefined, auth)).json()
          const resolve = (version: string, choice: string, auth = teacher) => api('integrations/journal/resolve-all', 'POST', { version, choice }, auth)
          const item = (id: string) => JSON.parse(String(db.prepare('SELECT data FROM items WHERE email=? AND id=?').get(email, id)!.data))
          try {
            const add = db.prepare('INSERT INTO items(email,id,revision,data) VALUES(?,?,3,?)')
            const link = db.prepare(`INSERT INTO journal_links(email,item_id,field,base,observed,conflict)
              VALUES(?,?,?,'Avant',?,?)`)
            for (const owner of [email, other]) {
              for (const id of [a, b, draft]) {
                add.run(owner, id, JSON.stringify(local))
                link.run(owner, id, 'content', 'Distant', Number(id !== draft))
                link.run(owner, id, 'homework', 'Relire', Number(id === b))
              }
            }
            const first = await read()
            assert.equal(first.conflicts.length, 2)
            assert.equal((await resolve(first.version, 'restore')).status, 400)
            assert.equal((await resolve(first.version, 'remote', second)).status, 409)
            db.prepare('UPDATE items SET revision=revision+1 WHERE email=? AND id=?').run(email, b)
            assert.equal((await resolve(first.version, 'remote')).status, 409)
            const revised = await read()
            db.prepare('UPDATE journal_links SET observed=\'Corrigé\' WHERE email=? AND item_id=? AND field=\'content\'').run(email, b)
            assert.equal((await resolve(revised.version, 'remote')).status, 409)
            assert.deepEqual(item(a), local)
            assert.equal((await read()).conflicts.length, 2)
            const attachments = [{ label: 'Plan.pdf', providerName: 'Plan.pdf', libraryId: 'plan' }]
            const ops = [{ insert: 'Distant\n' }]
            const native = [{ id: 'bloc', title: 'Angles', ops, attachments }]
            db.prepare(`UPDATE journal_links SET native_base='[]',native_observed=? WHERE email=? AND item_id=? AND field='content'`)
              .run(JSON.stringify(native), email, a)
            const current = await read()
            const markDraft = db.prepare(`UPDATE journal_links SET conflict=? WHERE email=? AND item_id=? AND field='content'`)
            markDraft.run(1, email, draft)
            assert.equal((await resolve(current.version, 'local')).status, 409)
            assert.equal((await read()).conflicts.length, 3)
            markDraft.run(0, email, draft)
            assert.deepEqual(await (await resolve(current.version, 'remote')).json(), { resolved: 2 })
            assert.deepEqual(item(a), {
              ...local, content: 'Distant', contentId: 'bloc', lessonTitle: 'Angles', contentOps: ops, attachments, additionalContents: []
            })
            assert.deepEqual(item(b), { ...local, content: 'Corrigé', homework: 'Relire', assignments: [{ text: 'Relire' }] })
            assert.deepEqual(item(draft), local)
            assert.equal((await resolve(current.version, 'remote')).status, 409)
            assert.equal((await read()).conflicts.length, 0)
            const remaining = await read(second)
            assert.equal(remaining.conflicts.length, 2)
            assert.deepEqual(await (await resolve(remaining.version, 'local', second)).json(), { resolved: 2 })
            const state = await (await api('integrations/journal/sync', 'POST', {}, second)).json()
            assert.equal(state.conflicts, 0)
            assert.ok(state.pendingItems.includes(a) && state.pendingItems.includes(b))
            assert.deepEqual(JSON.parse(String(db.prepare('SELECT data FROM items WHERE email=? AND id=?').get(other, b)!.data)), local)
          }
          finally {
            for (const id of [a, b, draft]) {
              db.prepare('DELETE FROM journal_links WHERE item_id=?').run(id)
              db.prepare('DELETE FROM items WHERE id=?').run(id)
            }
            db.close()
          }
        })
        await t.test('les anciens imports incomplets récupèrent uniquement les documents manquants au premier passage', async () => {
          const db = new DatabaseSync(join(dir, 'db'))
          const email = 'enseignant@example.invalid'
          const source = { kind: 'lesson', title: 'Maths', start: '2026-11-18T10:00:00Z', sourceDescription: 'Classes : 4D' }
          const local = {
            ...source, sourceSnapshot: source, fromFeed: true, schoolId: 'college', nativeJournalRead: true,
            contentId: 'ancien', lessonTitle: 'Angles', content: 'Tracer.', contentOps: [{ insert: 'Tracer.\n' }],
            attachments: [], additionalContents: [], homework: 'Relire.', assignments: [{ id: 'exo', text: 'Relire.', due: '19/11/2026' }],
            todos: [{ id: 'papier', text: 'Photocopier', done: false }]
          }
          const attachments = [{ label: 'Plan.pdf', providerName: 'Plan.pdf', libraryId: 'plan' }]
          const content = [{ id: 'nouveau', title: local.lessonTitle, ops: local.contentOps, attachments }]
          const work = [{ ...local.assignments[0], id: 'nouvel-exo', attachments }]
          const id = randomUUID(), draft = randomUUID(), known = randomUUID(), unchecked = randomUUID()
          try {
            const add = db.prepare('INSERT INTO items(email,id,revision,data) VALUES(?,?,3,?)')
            const track = db.prepare(`INSERT INTO journal_links(email,item_id,field,base,observed,native_base,native_observed,conflict,checked_revision)
              VALUES(?,?,?,'',?,?,?,1,?)`)
            for (const key of [id, draft, known, unchecked]) {
              add.run(email, key, JSON.stringify(key === draft ? { ...local, lessonTitle: 'Mon titre' } : local))
              const prior = key === known ? JSON.stringify([{ ...content[0], id: 'initial', title: 'Version précédente' }]) : '[]'
              track.run(email, key, 'content', local.content, prior, JSON.stringify(content), key === unchecked ? 2 : 3)
            }
            track.run(email, id, 'homework', local.homework, '[]', JSON.stringify(work), 3)
            db.exec(revisions.find(revision => revision.name === '0023_calendar_documents.sql')!.sql)
            const sync = async () => (await (await api('integrations/journal/sync', 'POST', {}, teacher)).json())
            const state = await sync()
            assert.equal(state.conflicts, 3)
            assert.ok(!state.pendingItems.includes(id))
            const saved = () => db.prepare('SELECT revision,data FROM items WHERE id=?').get(id)!
            const item = saved()
            assert.deepEqual(JSON.parse(String(item.data)), { ...local, contentId: 'nouveau', attachments, assignments: work })
            assert.equal(db.prepare('SELECT count(*) AS n FROM journal_links WHERE item_id=? AND native_base=native_observed AND conflict=0').get(id)!.n, 2)
            assert.equal((await sync()).conflicts, 3)
            assert.deepEqual(saved(), item)
            for (const key of [draft, known, unchecked]) {
              assert.equal(db.prepare('SELECT revision FROM items WHERE id=?').get(key)!.revision, 3)
            }
          }
          finally {
            for (const key of [id, draft, known, unchecked]) {
              db.prepare('DELETE FROM journal_links WHERE item_id=?').run(key)
              db.prepare('DELETE FROM items WHERE id=?').run(key)
            }
            db.close()
          }
        })
        await t.test('les anciens conflits de référence convergent au prochain passage, une seule fois', async () => {
          const id = randomUUID()
          const data = {
            kind: 'lesson', title: 'Géométrie', start: '2026-12-01T13:06:00Z', contentId: 'contenu-avant', content: 'Triangles',
            homework: 'Exercice 2', assignments: [{ id: 'devoir-avant', text: 'Exercice 2' }],
            todos: [{ id: 'papier', text: 'Photocopier', done: false }]
          }
          assert.equal((await api('items/' + id, 'PUT', { ...create, data }, teacher)).status, 200)
          const db = new DatabaseSync(join(dir, 'db'))
          try {
            const block = (id: string, text: string) => [{ id, title: '', ops: [{ insert: text + '\n' }], attachments: [] }]
            const track = db.prepare(`INSERT INTO journal_links(email,item_id,field,base,observed,native_base,native_observed,conflict,checked_revision)
            SELECT email,id,?,'Avant',?,?,?,1,revision FROM items WHERE id=?`)
            track.run('content', 'Triangles', JSON.stringify(block('contenu-avant', 'Avant')), JSON.stringify(block('contenu-après', 'Triangles')), id)
            track.run('homework', 'Exercice 2', JSON.stringify([{ id: 'devoir-avant', text: 'Avant' }]), JSON.stringify([{ id: 'devoir-après', text: 'Exercice 2' }]), id)
            db.exec(revisions.find(revision => revision.name === '0017_journal_references.sql')!.sql)
            const sync = async () => (await (await api('integrations/journal/sync', 'POST', {}, teacher)).json())
            assert.equal((await sync()).conflicts, 0)
            const item = () => db.prepare('SELECT revision,data FROM items WHERE id=?').get(id)!
            const saved = item()
            const stored = JSON.parse(String(saved.data))
            assert.equal(stored.contentId, 'contenu-après')
            assert.deepEqual(stored.assignments, [{ id: 'devoir-après', text: 'Exercice 2' }])
            assert.deepEqual(stored.todos, data.todos)
            assert.equal(db.prepare('SELECT count(*) AS n FROM journal_links WHERE item_id=? AND native_base=native_observed AND conflict=0').get(id)!.n, 2)
            assert.ok(!(await sync()).pendingItems.includes(id))
            assert.equal(item().revision, saved.revision)
          }
          finally { db.close() }
        })
      }
      if (!paid) {
        for (const retired of ['pair', 'observe']) {
          assert.equal((await api('integrations/journal/' + retired, 'POST', {}, teacher)).status, 404)
        }
        const teacherRoute = 'integrations/teacher'
        const portal = 'https://school.example.invalid/pronote/professeur.html'
        const info = await (await api(teacherRoute, 'GET', undefined, teacher)).json()
        assert.ok(info.entPortals.some((p: {
          id: string
        }) => p.id === 'toutatice'))
        const unknown = { action: 'entStart', ent: 'https://other.example', portal }
        assert.equal((await api(teacherRoute, 'POST', unknown, teacher)).status, 400)
        const ent = await (await api(teacherRoute, 'POST', { action: 'entStart', portal, ent: 'toutatice' }, teacher)).json()
        assert.equal(ent.entUrl, 'https://www.toutatice.fr/')
        assert.equal(ent.flow, undefined)
        assert.equal((await api(teacherRoute, 'POST', {
          action: 'devicePin',
          portal,
          pin: '1234',
          challenge: 'expired'
        }, teacher)).status, 409)
        assert.equal((await api(teacherRoute, 'POST', {
          action: 'deviceQr',
          code: '1234',
          qr: {
            url: 'https://offsite.invalid/mobile.professeur.html',
            login: 'test',
            jeton: 'test'
          }
        }, teacher)).status, 400)
      }
      const shortcut = randomUUID()
      if (!paid) {
        await t.test('une règle de masquage circule entre le web et le mobile du même carnet', async () => {
          const mobile = { Authorization: 'Bearer ' + teacher.Cookie!.split('=')[1] }
          const id = '5c6f0453-c970-8a60-b451-65a7fbcfc7b7'
          const data = { kind: 'lessonVisibility', title: 'Collège Létot - Bayeux', visibilitySchool: 'https://ecole.example/pronote/professeur.html' }
          const before = await (await api('items?after=0', 'GET', undefined, mobile)).json()
          const rule = await api('items/' + id, 'PUT', { ...create, data }, teacher)
          assert.equal(rule.status, 200)
          const changes = await (await api('items?after=' + before.cursor, 'GET', undefined, mobile)).json()
          assert.equal(changes.items.length, 1)
          assert.deepEqual(changes.items[0].data, data)
          assert.equal((await (await api('items', 'GET', undefined, second)).json()).items.some((row: { id: string }) => row.id === id), false)
          const removal = await api('items/' + id, 'PUT', { data, baseRevision: changes.items[0].revision, deleted: true }, mobile)
          assert.equal(removal.status, 200)
          const updated = await (await api('items?after=' + changes.cursor, 'GET', undefined, teacher)).json()
          assert.equal(updated.items[0].deleted, true)
        })
      }
      const link = {
        ...create,
        data: {
          kind: 'link',
          title: 'Médiathèque',
          url: 'https://exemple.fr/ressources'
        }
      }
      assert.equal((await api('items/' + shortcut, 'PUT', link, teacher)).status, 200)
      assert.equal((await api('items/' + randomUUID(), 'PUT', {
        ...link,
        data: {
          ...link.data,
          url: 'javascript:alert(1)'
        }
      }, teacher)).status, 400)
      if (paid) {
        await writeFile(statusFile, 'inactive')
        assert.equal((await (await api('billing/refresh', 'POST', {}, teacher)).json()).active, false)
        assert.equal((await api('items/' + randomUUID(), 'PUT', create, teacher)).status, 402)
      }
      if (!paid) {
        const route = 'integrations/teacher'
        const run = (action: string, body: object = {}, auth = teacher) =>
          api(route, 'POST', { action, ...body }, auth)
        const portal = 'https://school.example.invalid/professeur.html'
        assert.equal((await api('integrations/pronote', 'POST', { url: 'https://school.example.invalid/calendar.ics' }, teacher)).status, 200)
        assert.equal((await run('start', { portal })).status, 400)
        const db = new DatabaseSync(join(dir, 'db'))
        try {
          db.prepare('INSERT INTO teacher_links(email,portal,identity,label,url,last_refresh) SELECT email,?,?,?,url,? FROM feeds WHERE email=?')
            .run(portal, 'old-account', 'Professeur', Date.now(), 'enseignant@example.invalid')
          db.prepare('UPDATE items SET data=json_set(data,\'$.schoolId\',?,\'$.schoolPortal\',?) WHERE id=?')
            .run('old-account', portal, lesson.id)
        }
        finally { db.close() }
        const status = await (await api(route, 'GET', undefined, teacher)).json()
        assert.equal(status.label, 'Professeur')
        assert.deepEqual(status.windows, [])
        assert.equal((await (await api(route, 'GET', undefined, second)).json()).schools.length, 0)
        assert.equal((await run('read', { itemId: lesson.id }, second)).status, 404)
        const calendar = await (await run('read', { itemId: lesson.id })).json()
        assert.equal(calendar.provider, 'calendar')
        assert.equal(calendar.connectPortal, portal)
        await t.test('l’actualisation explicite du cahier attend un import plus long qu’un aperçu', async () => {
          const db = new DatabaseSync(join(dir, 'db'))
          try {
            db.prepare('INSERT INTO journal_runs VALUES(?,?,?)').run('enseignant@example.invalid', 'calendar', Date.now() + 3400)
            const result = await run('read', { itemId: lesson.id, nativeOnly: true })
            // This fixture only has an iCal link. The teacher check must run after the import.
            assert.equal(result.status, 409)
            assert.equal((await result.json()).data.code, 'teacher_login_required')
            assert.equal(db.prepare('SELECT 1 FROM journal_runs WHERE email=?').get('enseignant@example.invalid'), undefined)
          }
          finally { db.close() }
        })
        const edit = await run('categorySet', { itemId: lesson.id })
        assert.equal(edit.status, 409)
        assert.equal((await edit.json()).data.code, 'teacher_login_required')
        assert.equal((await run('unlink', { portal })).status, 200)
        assert.equal((await (await api(route, 'GET', undefined, teacher)).json()).schools.length, 0)
        await t.test('le jeton survit à la perte du profil et une demande de PIN reprend la même liaison', async () => {
          const portal = 'https://school.example.invalid/device/professeur.html'
          const pair = (username: string) => run('devicePassword', { portal, username, password: 'Local test' })
          const rejected = await pair('inconnu')
          assert.equal(rejected.status, 409)
          assert.match((await rejected.json()).data.message, /identifiants/)
          assert.equal((await pair('prof')).status, 200)
          const deviceDb = new DatabaseSync(join(dir, 'db'))
          try {
            const link = () => deviceDb.prepare('SELECT identity,device FROM teacher_links WHERE portal=?').get(portal)!
            const status = async (auth = teacher) => (await (await api(route, 'GET', undefined, auth)).json()).schools[0]
            const { identity, device } = link()
            const warm = () => run('warm', { schoolId: identity })
            assert.equal((await warm()).status, 200)
            assert.equal(link().device, device)
            const refresh = await api('integrations/pronote/refresh', 'POST', { portal, force: true }, teacher)
            assert.equal(refresh.status, 502)
            assert.equal((await status()).renewalRequired, false)
            assert.notEqual(link().device, device)
            const prompt = await warm()
            assert.equal(prompt.status, 409)
            assert.match((await prompt.json()).data.message, /PIN/)
            const { challenge } = await status()
            assert.ok(challenge)
            assert.equal((await status()).renewalRequired, false)
            assert.equal((await warm()).status, 409)
            assert.equal((await status()).challenge, challenge)
            const confirm = (auth = teacher) => run('devicePin', { portal, pin: '1234', challenge }, auth)
            assert.equal((await confirm(second)).status, 409)
            const phone = await login('enseignant@example.invalid', true)
            assert.equal((await status(phone)).challenge, undefined)
            const concurrent = await run('warm', { schoolId: identity }, phone)
            assert.equal(concurrent.status, 409)
            assert.match((await concurrent.json()).data.message, /confirmation par PIN/)
            assert.equal((await confirm(phone)).status, 409)
            assert.equal((await status()).challenge, challenge)
            assert.equal((await confirm()).status, 200)
            assert.equal((await run('warm', { schoolId: identity }, phone)).status, 200)
            assert.equal((await status()).challenge, undefined)
            assert.equal((await confirm()).status, 409)
            assert.equal((await warm()).status, 200)
            assert.equal(link().identity, identity)
            // Simulate an obsolete token. Only a confirmed sign-in clears the refusal.
            deviceDb.prepare('UPDATE teacher_links SET device=? WHERE portal=?').run(device!, portal)
            const refused = await warm()
            assert.equal(refused.status, 409)
            assert.equal((await refused.json()).data.code, 'teacher_login_required')
            assert.equal((await status(phone)).renewalRequired, true)
            assert.equal((await pair('inconnu')).status, 409)
            assert.equal((await status()).renewalRequired, true)
            assert.equal((await pair('prof')).status, 200)
            assert.equal((await status(phone)).renewalRequired, false)
            assert.equal(link().identity, identity)
          }
          finally {
            deviceDb.close()
            await run('unlink', { portal })
          }
        })
      }
      if (!paid) {
        await t.test('un cahier précédemment introuvable accepte la préparation du bon créneau de 4D', async () => {
          const db = new DatabaseSync(join(dir, 'db'))
          const first = randomUUID(), second = randomUUID()
          const data = {
            kind: 'lesson',
            fromFeed: true,
            title: 'Mathématiques',
            group: '4D',
            start: '2026-11-30T13:29:00.000Z',
            journalAccess: 'unavailable'
          }
          try {
            const insert = db.prepare('INSERT INTO items(email,id,revision,deleted,data) VALUES(?,?,1,0,?)')
            insert.run('enseignant@example.invalid', first, JSON.stringify(data))
            insert.run('enseignant@example.invalid', second, JSON.stringify({
              ...data, start: '2026-11-30T14:37:00.000Z', journalAccess: 'editable', content: 'Séance suivante'
            }))
            const response = await api('items/' + first, 'PUT', {
              baseRevision: 1, deleted: false, data: { ...data, content: 'Calcul mental', homework: 'Exercice 2' }
            }, teacher)
            assert.equal(response.status, 200)
            const stored = (await response.json()).item.data
            assert.equal(stored.content, 'Calcul mental')
            assert.equal(stored.homework, 'Exercice 2')
            assert.equal(stored.start, data.start)
            assert.equal(stored.journalAccess, undefined)
            const next = db.prepare('SELECT revision, json_extract(data, ?) AS content FROM items WHERE id=?').get('$.content', second)
            assert.equal(next?.revision, 1)
            assert.equal(next?.content, 'Séance suivante')
          }
          finally { db.close() }
        })
      }
      if (!paid) {
        await t.test('un ancien client peut enregistrer le pense-bête sans écraser le créneau ni le cahier verrouillé', async () => {
          const id = randomUUID(), path = 'items/' + id
          const data = {
            kind: 'lesson',
            fromFeed: true,
            title: 'Mathématiques',
            start: '2026-11-23T08:00:00.000Z',
            end: '2026-11-23T09:00:00.000Z',
            group: '4D',
            location: 'A12',
            journalAccess: 'locked',
            content: 'Séance publiée',
            homework: 'Exercice 2'
          }
          const db = new DatabaseSync(join(dir, 'db'))
          try {
            db.prepare('INSERT INTO items(email,id,revision,deleted,data) VALUES(?,?,1,0,?)')
              .run('enseignant@example.invalid', id, JSON.stringify(data))
          }
          finally { db.close() }
          const todos = [{ id: '1', text: 'Prendre les compas', done: false }]
          const response = await api(path, 'PUT', {
            baseRevision: 1,
            deleted: false,
            data: {
              kind: 'meeting',
              title: 'Autre séance',
              start: '2026-11-24T08:00:00Z',
              location: 'B14',
              journalAccess: 'editable',
              content: '',
              homework: '',
              assignments: [],
              todos,
              reminderMinutes: 15
            }
          }, teacher)
          assert.equal(response.status, 200)
          assert.deepEqual((await response.json()).item.data, { ...data, todos, reminderMinutes: 15 })
        })
      }
      if (!paid) {
        const archive = JSON.parse(await readFile(new URL('../../packages/shared/fixtures/notebook-v1.json', import.meta.url), 'utf8'))
        const restore = (items = archive.items) => api('items/restore', 'POST', { items }, teacher)
        const [fileId, bytes] = Object.entries(archive.files)[0]!
        assert.equal((await restore()).status, 400)
        assert.equal((await api('files', 'POST', { bytes }, teacher)).status, 200)
        // Client archives must never be allowed to attach an entry to a teacher account.
        archive.items[0].data.schoolId = 'foreign'
        assert.deepEqual(await (await restore()).json(), { restored: 5, erased: 0 })
        assert.deepEqual(await (await restore()).json(), { restored: 0, erased: 0 })
        assert.equal((await restore([archive.items[0], archive.items[0]])).status, 400)
        const list = (await (await api('items', 'GET', undefined, teacher)).json()).items
        const row = list.find((i: { id: string }) => i.id === archive.items[0].id)
        assert.equal(row.data.schoolId, undefined)
        assert.equal(row.data.additionalContents[0].attachments[0].fileId, fileId)
        const path = 'items/' + row.id
        assert.equal((await api(path, 'PUT', { data: row.data, deleted: true, baseRevision: row.revision }, teacher)).status, 200)
        assert.deepEqual(await (await restore()).json(), { restored: 1, erased: 0 })
        // Neither an older backup nor an offline edit brings back an entry cleared with the previous school year.
        const cleared = (await (await api('items', 'GET', undefined, teacher)).json()).items.find((i: { id: string }) => i.id === row.id)
        const db = new DatabaseSync(join(dir, 'db'))
        try {
          db.prepare(`UPDATE items SET data='{"kind":"note","title":"Fiche effacée","annualReset":true}',deleted=1,revision=revision+1 WHERE id=?`).run(row.id)
          db.prepare('DELETE FROM lesson_files WHERE email=? AND file_id=?').run('enseignant@example.invalid', fileId)
        }
        finally { db.close() }
        assert.deepEqual(await (await restore()).json(), { restored: 0, erased: 1 })
        const lateDelete = await api(path, 'PUT', { data: row.data, deleted: true, baseRevision: cleared.revision + 1 }, teacher)
        assert.equal(lateDelete.status, 200)
        const tombstone = (await lateDelete.json()).item
        assert.equal(tombstone.revision, cleared.revision + 1)
        assert.deepEqual(tombstone.data, { kind: 'note', title: 'Fiche effacée', annualReset: true })
        assert.deepEqual(await (await restore([archive.items[0], { id: randomUUID(), data: { kind: 'note', title: 'À conserver' } }])).json(), { restored: 1, erased: 1 })
        const revived = await api(path, 'PUT', { data: row.data, deleted: false, baseRevision: cleared.revision + 1 }, teacher)
        assert.equal(revived.status, 409)
        assert.match((await revived.json()).message, /changement d’année scolaire/)
        assert.equal((await api('items/restore', 'POST', { items: archive.items }, second)).status, 400)
      }
      let calendarPath = ''
      await t.test('lien iCal privé, choix des catégories, actualisation, masquage et révocation', async () => {
        async function billing(active: boolean) {
          if (paid) {
            await writeFile(statusFile, active ? 'active' : 'inactive')
            assert.equal((await (await api('billing/refresh', 'POST', {}, teacher)).json()).active, active)
          }
        }
        await billing(true)
        const save = (kinds: string[], id: string | null = null) => api('calendar', 'PUT', { id, kinds }, teacher)
        assert.equal((await api('calendar')).status, 401)
        assert.equal((await api('calendar.ics', 'GET', undefined, teacher)).status, 404)
        for (const kinds of [[], ['note'], ['task', 'task']]) {
          assert.equal((await save(kinds)).status, 400)
        }
        const data = {
          kind: 'lesson', title: 'Géométrie privée', start: '2027-01-08T10:00:00Z',
          reminderMinutes: 5, content: 'Ne pas diffuser'
        }
        const route = 'items/' + randomUUID()
        assert.equal((await api(route, 'PUT', { ...create, data }, teacher)).status, 200)
        if (!paid) {
          const other = { ...data, title: 'Autre carnet' }
          assert.equal((await api('items/' + randomUUID(), 'PUT', { ...create, data: other }, second)).status, 200)
        }
        const created = await save(['task'])
        assert.equal(created.status, 200)
        const link = await created.json()
        assert.match(link.path, /^\/api\/calendar\.ics\?key=[a-f0-9]{32}\.[a-f0-9]{64}$/)
        assert.deepEqual(await (await api('calendar', 'GET', undefined, teacher)).json(), link)
        assert.equal((await (await api('calendar', 'GET', undefined, second)).json()).path, null)
        const url = appOrigin + link.path
        assert.equal((await fetch(url.slice(0, -1) + (url.endsWith('a') ? 'b' : 'a'))).status, 404)
        const empty = await fetch(url)
        assert.equal(empty.status, 200)
        assert.match(empty.headers.get('content-type')!, /^text\/calendar/)
        assert.match(empty.headers.get('cache-control')!, /no-store/)
        assert.doesNotMatch(await empty.text(), /Géométrie privée/)
        assert.equal((await (await save(['lesson'], link.id)).json()).path, link.path)
        const result = await fetch(url, { headers: { 'If-None-Match': empty.headers.get('etag')! } })
        assert.equal(result.status, 200)
        const file = await result.text()
        assert.match(file, /SUMMARY:Géométrie privée/)
        assert.match(file, /TRIGGER:-PT5M/)
        assert.doesNotMatch(file, /Ne pas diffuser|Autre carnet|key=|enseignant@example/)
        const headers = { 'If-None-Match': result.headers.get('etag')! }
        assert.equal((await fetch(url, { headers })).status, 304)
        const moved = { ...data, start: '2027-01-09T10:00:00Z' }
        assert.equal((await api(route, 'PUT', { ...create, data: moved, baseRevision: 1 }, teacher)).status, 200)
        assert.match(await (await fetch(url, { headers })).text(), /DTSTART:20270109T100000Z/)
        const rule = { kind: 'lessonVisibility', title: data.title, visibilitySchool: '' }
        assert.equal((await api('items/' + randomUUID(), 'PUT', { ...create, data: rule }, teacher)).status, 200)
        assert.doesNotMatch(await (await fetch(url)).text(), /Géométrie privée/)
        assert.equal((await api('calendar', 'DELETE', { id: link.id }, second)).status, 409)
        await billing(false)
        assert.equal((await api('calendar', 'DELETE', { id: link.id }, teacher)).status, 200)
        await billing(true)
        assert.equal((await save(['lesson'], link.id)).status, 409)
        calendarPath = (await (await save(['lesson'])).json()).path
        assert.notEqual(calendarPath, link.path)
        assert.equal((await fetch(url, { headers })).status, 404)
      })
      await t.test('la suppression révoque les sessions, efface les données et isole les autres carnets', async () => {
        const owner = 'enseignant@example.invalid'
        const original = (await (await api('auth/me', 'GET', undefined, teacher)).json()).accountId
        const phone = await login(owner, true)
        const erase = (confirmEmail: string, headers = teacher) => api('auth/account', 'DELETE', { confirmEmail }, headers)
        assert.equal((await erase('collegue@example.invalid')).status, 400)
        assert.equal((await erase(owner, {})).status, 401)
        const file = Buffer.from('document privé du carnet')
        const id = createHash('sha256').update(file).digest('hex')
        const db = new DatabaseSync(join(dir, 'db'))
        try {
          const key = createHash('sha256').update(owner).digest('hex') + '/' + id + '/' + randomUUID()
          db.prepare('INSERT INTO lesson_files VALUES(?,?,?,?,?)').run(owner, id, key, file.length, Date.now())
          db.prepare('INSERT INTO lesson_files VALUES(?,?,?,?,?)').run('collegue@example.invalid', id, 'another-key', file.length, Date.now())
          assert.equal((await erase(owner)).status, 200)
          assert.equal((await api('auth/me', 'GET', undefined, teacher)).status, 410)
          const removed = await api('items', 'GET', undefined, phone)
          assert.equal(removed.status, 410)
          assert.equal((await removed.json()).data.code, 'account_deleted')
          assert.equal((await api('auth/me', 'GET', undefined, second)).status, 200)
          for (const { name } of db.prepare('SELECT name FROM sqlite_master WHERE type=\'table\'').all()) {
            const columns = db.prepare('SELECT name FROM pragma_table_info(?)').all(name)
            if (columns.some(column => column.name === 'email')) {
              assert.equal(db.prepare('SELECT count(*) AS n FROM ' + name + ' WHERE email=?').get(owner)?.n, 0, String(name))
            }
          }
          assert.ok(db.prepare('SELECT 1 FROM lesson_files WHERE object_key=?').get('another-key'))
          const fresh = await login(owner, false)
          if (calendarPath) {
            assert.equal((await fetch(appOrigin + calendarPath)).status, 404)
          }
          assert.notEqual((await (await api('auth/me', 'GET', undefined, fresh)).json()).accountId, original)
          assert.deepEqual((await (await api('items', 'GET', undefined, fresh)).json()).items, [])
          assert.equal((await erase(owner, phone)).status, 410)
          assert.equal((await api('auth/me', 'GET', undefined, fresh)).status, 200)
        }
        finally { db.close() }
      })
    }
  )
}
