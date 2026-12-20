import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import test from 'node:test'
import { readFile } from 'node:fs/promises'
import { chromium, type Locator, type Page } from 'playwright-core'
import manifest from '../../package.json' with { type: 'json' }
import { lessonCategoryKey } from '../shared/lesson-categories.ts'

const origin = process.env.CAFELATTE_TEST_ORIGIN || 'http://localhost:3000'
const pages = [
  ['Mes séances', '/carnet/seances'],
  ['Pense-bête', '/carnet/notes'],
  ['Écran de classe', '/carnet/ecran'],
  ['Mes liens', '/carnet/liens'],
  ['PRONOTE', '/carnet/pronote'],
  ['Mon compte', '/carnet/compte'],
  ['Agenda', '/carnet']
]

/** Pick an option in an OpenVue list. Its options open in a panel attached to the page. */
async function choose(scope: Page | Locator, field: string, option: string) {
  await scope.getByRole('combobox', { name: field, exact: true }).click()
  const page = 'page' in scope ? scope.page() : scope
  await page.getByRole('listbox').getByRole('option', { name: option, exact: true }).click()
}

/** Read the label of the option shown by an OpenVue list. */
const chosen = (scope: Page | Locator, field: string) =>
  scope.getByRole('combobox', { name: field, exact: true }).innerText().then(text => text.trim())

async function mockSignIn(page: Page, offerMode: 'free' | 'revenuecat') {
  const email = 'prof@example.invalid'
  let signedIn = false
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const path = new URL(route.request().url()).pathname
    if (path === '/api/auth/me' && !signedIn) {
      return route.fulfill({ status: 401, json: {} })
    }
    if (path === '/api/auth/verify') {
      if (route.request().postDataJSON().code !== '123456') {
        return route.fulfill({ status: 400, json: { message: 'Code incorrect.' } })
      }
      signedIn = true
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email },
      '/api/auth/verify': { email },
      '/api/items': { items: [] },
      '/api/integrations/pronote': { connected: false },
      '/api/integrations/teacher': { schools: [] },
      '/api/instance': {
        emailLogin: true,
        durations: { loginCodeMinutes: 10, webSessionHours: 8, rememberedWebSessionDays: 30 },
        offer: { mode: offerMode, available: true }
      },
      '/api/billing': { enabled: true, active: false }
    }
    await route.fulfill({ json: responses[path] ?? {} })
  })
  return email
}

test('la connexion ouvre la rubrique demandée après le code ou avec une session existante', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const email = await mockSignIn(page, 'revenuecat')
  await page.goto(origin + '/connexion?suivant=/carnet/notes')
  await page.getByLabel('Adresse e-mail').fill(email)
  await page.getByRole('button', { name: 'Recevoir un code' }).click()
  const code = page.getByLabel('Code de connexion')
  const verify = page.getByRole('button', { name: 'Vérifier le code' })
  const remember = page.getByRole('checkbox', { name: /Rester connecté pendant 30 jours/ })
  assert.equal(await remember.isChecked(), false)
  await remember.check()
  await code.fill('000000')
  await verify.click()
  await page.getByRole('alert').waitFor()
  await code.fill('123456')
  const verification = page.waitForRequest(request => new URL(request.url()).pathname === '/api/auth/verify')
  await verify.click()
  assert.equal((await verification).postDataJSON().rememberMe, true)
  await page.waitForURL(origin + '/carnet/notes')

  await page.goto(origin + '/connexion')
  await page.waitForURL(origin + '/carnet')
  await page.goBack()
  await page.waitForURL(origin + '/carnet/notes')
  await page.goto(origin + '/connexion?suivant=/carnet/liens')
  await page.waitForURL(origin + '/carnet/liens')
  await page.goto(origin + '/connexion?suivant=https://example.invalid')
  await page.waitForURL(origin + '/carnet')

  await page.goto(origin + '/connexion?carnet=local')
  await page.getByRole('button', { name: 'Quitter ma session et ouvrir le carnet local' }).waitFor()
  await page.goto(origin + '/inscription')
  await page.getByRole('button', { name: 'Souscrire à l’abonnement' }).waitFor()
  assert.equal(await page.getByRole('button', { name: 'Annuel', exact: true }).count(), 0)
  await page.route(new URL('/api/instance', origin).href, route => route.fulfill({
    json: { emailLogin: true, offer: { mode: 'revenuecat', available: true, amount: '2 €', period: 'par mois', annualAmount: '20 €' } }
  }))
  await page.goto(origin + '/inscription?formule=annuelle')
  await page.getByText('20 € par an').waitFor()
  await page.getByRole('button', { name: 'Mensuel', exact: true }).click()
  await page.getByText('2 € par mois').waitFor()
})

test('l’inscription ouvre le carnet si l’instance est gratuite ou si l’abonnement est actif', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const email = await mockSignIn(page, 'free')
  await page.goto(origin + '/inscription?suivant=/carnet/notes')
  await page.getByLabel('Adresse e-mail').fill(email)
  await page.getByRole('button', { name: 'Recevoir un code' }).click()
  await page.getByLabel('Code de connexion').fill('123456')
  await page.getByRole('button', { name: 'Vérifier le code' }).click()
  await page.waitForURL(origin + '/carnet/notes')
  await page.goto(origin + '/inscription')
  await page.waitForURL(origin + '/carnet')

  let releaseOffer!: () => void
  const offerPending = new Promise<void>((resolve) => {
    releaseOffer = resolve
  })
  await page.route(new URL('/api/instance', origin).href, async (route) => {
    await offerPending
    await route.fulfill({ json: { emailLogin: true, offer: { mode: 'revenuecat', available: true } } })
  })
  await page.route(new URL('/api/billing', origin).href, route => route.fulfill({
    status: 503,
    json: { message: 'Service momentanément indisponible.' }
  }), { times: 1 })
  await page.goto(origin + '/inscription?suivant=/carnet/liens')
  await page.getByText('Session ouverte avec ' + email + '.').waitFor()
  await page.getByRole('status').filter({ hasText: 'Vérification de votre inscription' }).waitFor()
  releaseOffer()
  await page.getByRole('alert').waitFor()
  await page.getByRole('button', { name: 'Réessayer' }).click()
  await page.getByRole('button', { name: 'Souscrire à l’abonnement' }).waitFor()
  assert.equal(await page.getByRole('alert').count(), 0)

  await page.route(new URL('/api/billing', origin).href, route => route.fulfill({ json: { active: true } }))
  await page.reload()
  await page.waitForURL(origin + '/carnet/liens')
  await page.goBack()
  await page.waitForURL(origin + '/carnet')
})

// Dialogs share one action bar: secondary actions first, then a confirmed save on the right.
async function checkSaveActions(dialog: Locator, secondary?: string) {
  const save = dialog.locator('.dialog-actions').getByRole('button', { name: 'Enregistrer', exact: true })
  await save.locator('svg').waitFor()
  if (!secondary) {
    return
  }
  const other = await dialog.locator('.dialog-actions').getByRole('button', { name: secondary }).boundingBox()
  assert.ok(other!.x < (await save.boundingBox())!.x, secondary)
}

// A segmented choice on a narrow screen spans its container with equal, unclipped choices.
async function checkNarrowChoices(control: Locator) {
  const layout = await control.evaluate((element) => {
    const parent = element.parentElement!, style = getComputedStyle(parent)
    const room = parent.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight)
    const buttons = [...element.querySelectorAll('button')]
    return {
      fills: element.getBoundingClientRect().width >= room - 1,
      widths: new Set(buttons.map(button => Math.round(button.getBoundingClientRect().width))).size,
      clipped: buttons.some(button => button.scrollWidth > button.clientWidth)
    }
  })
  assert.deepEqual(layout, { fills: true, widths: 1, clipped: false })
}

test('un carnet local fermé est reconnu même vide et conserve ses événements', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const reopen = page.getByRole('button', { name: 'Retrouver mon carnet local', exact: true })
  const close = page.getByRole('button', { name: 'Fermer le carnet local', exact: true })
  await page.goto(origin + '/connexion')
  await page.getByRole('button', { name: 'Créer un carnet local', exact: true }).click()
  await close.click()
  await reopen.waitFor()
  await page.goto(origin + '/inscription')
  await reopen.click()

  await page.getByRole('button', { name: 'Ajouter', exact: true }).first().click()
  const dialog = page.getByRole('dialog')
  assert.deepEqual(await dialog.locator('[aria-label="Type d’entrée"] button').allTextContents(), ['Cours', 'Événement'])
  await page.setViewportSize({ width: 320, height: 720 })
  await checkNarrowChoices(dialog.locator('[aria-label="Type d’entrée"]'))
  await page.setViewportSize({ width: 1280, height: 720 })
  await dialog.getByRole('button', { name: 'Événement', exact: true }).click()
  await dialog.getByLabel('Titre', { exact: true }).fill('Conseil de classe')
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await dialog.waitFor({ state: 'hidden' })
  await close.click()
  await reopen.waitFor()

  // A notebook from before the creation marker has only its saved entries.
  await page.evaluate(() => localStorage.removeItem('cafe-latte.local.created'))
  await page.reload()
  await reopen.click()
  await page.getByRole('button', { name: /Conseil de classe/ }).first().waitFor()
})

test('le minuteur conserve sa durée au démarrage et à la reprise en projection', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.clock.install({ time: new Date('2026-11-19T12:00:00Z') })
  await page.goto(new URL('/connexion?carnet=local', origin).href)
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.getByRole('link', { name: 'Écran de classe', exact: true }).click()
  const preview = page.locator('.board-shell .widget.module-timer [role="timer"]')
  assert.equal(await preview.innerText(), '5:00')
  await page.clock.pauseAt(new Date('2026-11-19T12:05:00Z'))
  await page.clock.runFor(375)
  await page.getByRole('button', { name: 'Démarrer le minuteur' }).dispatchEvent('click')
  assert.equal(await preview.innerText(), '5:00')
  await page.clock.runFor(1000)
  assert.equal(await preview.innerText(), '4:59')

  await page.clock.runFor(400)
  await page.getByRole('button', { name: 'Mettre en pause' }).dispatchEvent('click')
  await page.clock.runFor(3000)
  await page.getByRole('button', { name: 'Projeter' }).dispatchEvent('click')
  const projection = page.getByRole('dialog')
  const projectedTime = projection.locator('.widget.module-timer [role="timer"]')
  assert.equal(await projectedTime.innerText(), '4:59')
  await projection.getByRole('button', { name: 'Démarrer' }).dispatchEvent('click')
  assert.equal(await projectedTime.innerText(), '4:59')
  await page.clock.runFor(600)
  assert.equal(await projectedTime.innerText(), '4:58')
})

test('les horloges enregistrées démarrent dans l’aperçu sans interaction', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris' })
  await page.clock.install({ time: new Date('2026-12-04T10:01:00Z') })
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{ id: 'board', revision: 1, deleted: false, data: {
      kind: 'board', title: 'Horloges', layout: { columns: 2, widgets: [
        { id: 'digital', type: 'clock', showSeconds: true }, { id: 'dial', type: 'analog', showSeconds: true }
      ] }
    } }]))
  })
  await page.goto(origin + '/carnet/ecran')
  const digital = page.locator('.module-clock > strong')
  const hand = page.locator('.clock-face .second')
  const firstTime = await digital.innerText()
  const firstAngle = await hand.getAttribute('transform')
  await page.clock.runFor(2000)
  assert.notEqual(await digital.innerText(), firstTime)
  assert.notEqual(await hand.getAttribute('transform'), firstAngle)
})

test('les secondes de l’horloge et la durée du minuteur sont conservées, les prolongations restent temporaires', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris' })
  await page.clock.install({ time: new Date('2026-12-04T10:01:02Z') })
  await page.goto(new URL('/connexion?carnet=local', origin).href)
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.goto(new URL('/carnet/ecran', origin).href)
  const previewClock = page.locator('.board-shell .module-clock > strong')
  assert.match(await previewClock.innerText(), /^\d{2}:\d{2}$/)
  await page.getByLabel('Afficher les secondes').check()
  await page.getByLabel('Minutes', { exact: true }).fill('0')
  await page.getByLabel('Secondes', { exact: true }).fill('30')
  await page.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await page.getByText('Écran enregistré.').waitFor()
  await page.reload()
  assert.equal(await page.getByLabel('Afficher les secondes').isChecked(), true)
  const timer = page.locator('.board-shell .module-timer [role="timer"]')
  assert.equal(await timer.innerText(), '0:30')
  await page.clock.pauseAt(new Date('2026-12-04T10:02:30Z'))
  await page.getByRole('button', { name: 'Projeter' }).dispatchEvent('click')
  const projection = page.getByRole('dialog')
  const clock = projection.locator('.module-clock > strong')
  const countdown = projection.locator('.module-timer [role="timer"]')
  assert.equal(await clock.innerText(), '11:02:30')
  await projection.getByRole('button', { name: 'Démarrer le minuteur' }).dispatchEvent('click')
  await page.clock.runFor(1000)
  assert.equal(await clock.innerText(), '11:02:31')
  await projection.getByRole('button', { name: 'Ajouter 10 secondes' }).dispatchEvent('click')
  assert.equal(await countdown.innerText(), '0:39')
  await page.clock.runFor(1000)
  assert.equal(await countdown.innerText(), '0:38')
  await projection.getByRole('button', { name: 'Mettre en pause' }).dispatchEvent('click')
  await projection.getByRole('button', { name: 'Ajouter 1 minute' }).dispatchEvent('click')
  await page.clock.runFor(1000)
  assert.equal(await countdown.innerText(), '1:38')
  await projection.getByRole('button', { name: 'Retirer 10 secondes' }).dispatchEvent('click')
  assert.equal(await countdown.innerText(), '1:28')
  await projection.getByRole('button', { name: 'Retirer 1 minute' }).dispatchEvent('click')
  assert.equal(await countdown.innerText(), '0:28')
  await projection.getByRole('button', { name: 'Ajouter 1 seconde' }).dispatchEvent('click')
  await projection.getByRole('button', { name: 'Démarrer le minuteur' }).dispatchEvent('click')
  await projection.getByRole('button', { name: 'Retirer 1 seconde' }).dispatchEvent('click')
  await page.clock.runFor(1000)
  assert.equal(await countdown.innerText(), '0:27')
  await projection.getByRole('button', { name: 'Retirer 10 minutes' }).dispatchEvent('click')
  assert.equal(await countdown.innerText(), '0:00')
  assert.equal(await projection.getByRole('button', { name: 'Démarrer le minuteur' }).isDisabled(), true)
  await projection.getByRole('button', { name: 'Ajouter 10 minutes' }).dispatchEvent('click')
  assert.equal(await countdown.innerText(), '10:00')
  await page.clock.runFor(1000)
  assert.equal(await countdown.innerText(), '10:00')
  await projection.getByRole('button', { name: 'Réinitialiser le minuteur' }).dispatchEvent('click')
  assert.equal(await countdown.innerText(), '0:30')
})

test('la disposition libre est conservée après réouverture et en projection', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  await page.goto(new URL('/connexion?carnet=local', origin).href)
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.goto(new URL('/carnet/ecran', origin).href)
  await page.getByRole('button', { name: 'Placement libre', exact: true }).click()
  const timer = page.locator('.board-shell .module-timer')
  const before = await timer.boundingBox()
  await timer.getByRole('button', { name: /^Déplacer/ }).press('Shift+ArrowDown')
  await timer.getByRole('button', { name: /^Redimensionner/ }).press('Shift+ArrowLeft')
  const after = await timer.boundingBox()
  assert.ok(before && after && after.y > before.y && after.width < before.width)
  assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
  const frame = await timer.getAttribute('style')
  await page.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await page.getByText('Écran enregistré.').waitFor()
  await page.reload()
  await timer.getByRole('button', { name: /^Déplacer/ }).waitFor()
  assert.equal(await timer.getAttribute('style'), frame)
  await page.getByRole('button', { name: 'Projeter' }).click()
  const projection = page.getByRole('dialog')
  assert.equal(await projection.locator('.module-timer').getAttribute('style'), frame)
  assert.equal(await projection.locator('.placement-handle').count(), 0)
  // A portrait screen shows the composition at the editor's proportions, with bands around it.
  const stage = await projection.locator('.widget-grid.free').boundingBox()
  assert.ok(stage && Math.abs(stage.width / stage.height - 16 / 9) < 0.02)
})

test('le magnétisme centre une carte, puis l’apparence enregistrée accompagne la projection', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 } })
  await page.goto(new URL('/connexion?carnet=local', origin).href)
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.goto(new URL('/carnet/ecran', origin).href)
  await page.getByRole('button', { name: 'Ajouter un module Horloge analogique' }).click()
  await page.getByRole('button', { name: 'Placement libre', exact: true }).click()
  const canvas = page.locator('.board-shell .widget-grid')
  const analog = canvas.locator('.module-analog')
  await analog.hover()
  const handle = analog.getByRole('button', { name: /^Déplacer/ })
  await handle.scrollIntoViewIfNeeded()
  const area = await canvas.boundingBox(), card = await analog.boundingBox(), grip = await handle.boundingBox()
  assert.ok(area && card && grip)
  const x = grip.x + grip.width / 2, y = grip.y + grip.height / 2
  await page.mouse.move(x, y)
  await page.mouse.down()
  await page.mouse.move(x + area.x + area.width / 2 - card.x - card.width / 2 + 1,
    y + area.y + area.height / 2 - card.y - card.height / 2 + 1)
  await canvas.locator('.guide.horizontal').waitFor()
  await canvas.locator('.guide.vertical').waitFor()
  await page.mouse.up()
  assert.equal(await canvas.locator('.guide').count(), 0)
  const placed = await analog.boundingBox()
  assert.ok(placed && Math.abs(placed.x + placed.width / 2 - area.x - area.width / 2) <= 1)
  assert.ok(Math.abs(placed.y + placed.height / 2 - area.y - area.height / 2) <= 1)
  const titles = page.getByLabel('Afficher les titres des modules')
  assert.equal(await titles.isChecked(), true)
  assert.equal(await analog.getByRole('heading', { name: 'Horloge analogique' }).count(), 1)
  await titles.uncheck()
  assert.equal(await canvas.getByRole('heading').count(), 0)
  assert.equal(await page.locator('.widget-settings-head').getByText('Horloge analogique').count(), 1)
  await page.getByRole('slider').fill('65')
  await page.getByLabel('Aligner sur les repères').uncheck()
  await page.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await page.getByText('Écran enregistré.').waitFor()
  await page.reload()
  assert.equal(await titles.isChecked(), false)
  assert.equal(await page.getByRole('slider').inputValue(), '65')
  assert.equal(await page.getByLabel('Aligner sur les repères').isChecked(), false)
  await page.getByRole('button', { name: 'Projeter' }).click()
  const projection = page.getByRole('dialog')
  assert.match(await projection.locator('.clock-face').getAttribute('aria-label') ?? '', /^\d{2}:\d{2}$/)
  assert.equal(await projection.locator('.widget-grid').evaluate(el => getComputedStyle(el).getPropertyValue('--card-opacity').trim()), '65%')
  assert.equal(await projection.locator('.placement-handle, .guide, .widget h2').count(), 0)
  assert.equal(await projection.getByRole('region', { name: 'Horloge analogique' }).count(), 1)
  await projection.getByRole('button', { name: 'Quitter la projection' }).click()
  await titles.check()
  assert.equal(await analog.getByRole('heading', { name: 'Horloge analogique' }).count(), 1)
})

test('une projection haute peut défiler sans afficher de barre verticale', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 800, height: 480 } })
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    const widgets = Array.from({ length: 10 }, (_, i) => ({ id: 'm' + i, type: 'instruction', text: 'Étape ' + (i + 1) }))
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{ id: 'board', revision: 1, deleted: false, data: {
      kind: 'board', title: 'Atelier', layout: { columns: 1, widgets }
    } }]))
    // Exercise the dialog fallback, where the notebook can have its own visible scrollbar.
    Object.defineProperty(Element.prototype, 'requestFullscreen', { value: undefined })
  })
  await page.goto(origin + '/carnet/ecran')
  await page.getByRole('button', { name: 'Projeter' }).click()
  const projection = page.getByRole('dialog')
  assert.equal(await page.locator('html').evaluate(el => getComputedStyle(el).overflowY), 'hidden')
  const grid = projection.locator('.widget-grid')
  assert.ok(await grid.evaluate(el => el.scrollHeight > el.clientHeight))
  for (const element of [projection, grid, grid.locator('.widget').first()]) {
    assert.equal(await element.evaluate(el => getComputedStyle(el).scrollbarWidth), 'none')
  }
  await grid.hover()
  await page.mouse.wheel(0, 2000)
  await page.waitForFunction(() => (document.querySelector('.projection .widget-grid')?.scrollTop ?? 0) > 0)
  await projection.getByRole('button', { name: 'Quitter la projection' }).click()
  assert.notEqual(await page.locator('html').evaluate(el => getComputedStyle(el).overflowY), 'hidden')
})

test('l’aperçu reproduit la composition projetée en grille et en placement libre', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, screen: { width: 1600, height: 1000 } })
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{ id: 'board', revision: 1, deleted: false, data: {
      kind: 'board', title: 'Mathématiques', layout: { columns: 3, background: 'bing', widgets: [
        { id: 'clock', type: 'clock', span: 2, frame: { x: 0, y: 270, width: 657, height: 495 } },
        { id: 'timer', type: 'timer', minutes: 3, frame: { x: 677, y: 270, width: 322, height: 495 } }
      ] }
    } }]))
  })
  await page.route('**/api/backgrounds/bing', route => route.fulfill({ json: {
    url: 'data:image/svg+xml,<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"/>',
    page: 'https://example.org/', credit: 'Photo de classe'
  } }))
  await page.goto(origin + '/carnet/ecran')
  await page.locator('.board-credit').waitFor()
  await page.evaluate(() => document.fonts.ready)
  const geometry = (selector: string) => page.locator(selector).evaluate((el) => {
    const board = el.getBoundingClientRect()
    const boxes = ['.widget-grid', '.module-clock', '.module-timer', '.timer-actions button:first-child', '.timer-actions button:last-child', '.board-credit']
      .map((selector) => {
        const rect = el.querySelector(selector)!.getBoundingClientRect()
        return [(rect.x - board.x) / board.width, (rect.y - board.y) / board.height, rect.width / board.width, rect.height / board.height]
      })
    return { boxes, date: el.querySelector('.module-clock small')!.textContent }
  })
  for (const mode of ['Grille', 'Placement libre']) {
    await page.getByRole('button', { name: mode, exact: true }).click()
    const preview = await geometry('.board-shell')
    await page.getByRole('button', { name: 'Projeter', exact: true }).click()
    await page.getByRole('dialog').getByRole('button', { name: 'Quitter la projection' }).waitFor()
    const projection = await geometry('.projection')
    assert.equal(projection.date, preview.date)
    const projectedCoordinates = projection.boxes.flat()
    for (const [index, coordinate] of preview.boxes.flat().entries()) {
      const expected = projectedCoordinates[index]!
      assert.ok(Math.abs(coordinate - expected) < 0.002, mode + ' · ' + coordinate + ' ≉ ' + expected)
    }
    await page.getByRole('button', { name: 'Quitter la projection' }).click()
  }
})

test('la photo Bing se charge après une coupure et via le carnet si le navigateur bloque Bing', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris' })
  await page.clock.install({ time: new Date('2026-12-04T22:58:00Z') })
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{ id: 'board', revision: 1, deleted: false, data: {
      kind: 'board', title: 'Photo', layout: { columns: 1, background: 'bing', widgets: [{ id: 'clock', type: 'clock' }] }
    } }]))
  })
  let available = false
  await page.route('**/api/backgrounds/bing', route => available
    ? route.fulfill({ json: { url: 'https://www.bing.com/th?id=test', fallbackUrl: '/api/backgrounds/bing-image?id=test', credit: 'Photo du jour', page: 'https://www.bing.com' } })
    : route.fulfill({ status: 503, body: '' }))
  await page.route('https://www.bing.com/th?*', route => route.abort('blockedbyclient'))
  await page.route('**/api/backgrounds/bing-image?*', route => route.fulfill({
    contentType: 'image/svg+xml', body: '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"/>'
  }))
  await page.goto(origin + '/carnet/ecran')
  await page.getByText(/Photo indisponible pour le moment/).waitFor()
  available = true
  await page.clock.runFor(5000)
  const credit = page.locator('.board-credit')
  assert.equal(await credit.innerText(), 'Photo du jour')
  assert.match(await page.locator('.board-shell').getAttribute('style') ?? '', /bing-image\?id=test/)
  available = false
  await page.clock.pauseAt(new Date('2026-12-04T23:00:00Z'))
  await page.getByText(/L’image précédente reste affichée/).waitFor()
  assert.equal(await credit.innerText(), 'Photo du jour')
  await page.getByLabel('Ardoise bleue', { exact: true }).check()
  available = true
  await page.clock.runFor(5000)
  assert.equal(await credit.count(), 0)
})

test('le fond remplit toute la projection et le cadrage de la photo reste propre à chaque écran', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1440, height: 640 }, screen: { width: 1280, height: 960 } })
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    if (!localStorage.getItem('cafe-latte.local.v1')) {
      localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{
        id: 'fit', revision: 1, deleted: false, data: { kind: 'board', title: 'Projection', layout: {
          columns: 1, background: 'bing', widgets: [{ id: 'clock', type: 'clock' }]
        } }
      }]))
    }
    Object.defineProperty(Element.prototype, 'requestFullscreen', { value: async () => {} })
  })
  const photo = 'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="100" height="250"><rect width="100" height="250" fill="coral"/></svg>')
  await page.route('**/api/backgrounds/bing', route => route.fulfill({ json: { url: photo, page: 'https://example.org/', credit: 'Portrait' } }))
  await page.goto(origin + '/carnet/ecran')
  const fit = page.getByRole('combobox', { name: 'Ajustement du fond' })
  const shell = page.locator('.board-shell')
  await page.getByText('Portrait', { exact: true }).waitFor()
  assert.equal(await chosen(page, 'Ajustement du fond'), 'Remplir l’écran')
  const project = () => page.getByRole('button', { name: 'Projeter', exact: true }).click()
  const leave = () => page.getByRole('button', { name: 'Quitter la projection' }).click()
  await project()
  const card = shell.locator('.module-clock')
  const position = await card.boundingBox()
  assert.ok(await shell.evaluate(el => el.clientWidth > el.querySelector('.board-scene')!.getBoundingClientRect().width + 50))
  const layer = () => shell.evaluate((el) => {
    const css = getComputedStyle(el, '::after')
    return { fit: css.backgroundSize, fullWidth: css.width === el.clientWidth + 'px', blur: getComputedStyle(el, '::before').filter }
  })
  assert.deepEqual(await layer(), { fit: 'cover, cover', fullWidth: true, blur: 'none' })
  await leave()
  await choose(page, 'Ajustement du fond', 'Afficher l’image entière')
  await page.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await page.getByText('Écran enregistré.').waitFor()
  await page.reload()
  await page.getByText('Portrait', { exact: true }).waitFor()
  assert.equal(await chosen(page, 'Ajustement du fond'), 'Afficher l’image entière')
  await project()
  const entire = await layer()
  assert.equal(entire.fit, 'cover, contain')
  assert.equal(entire.fullWidth, true)
  assert.match(entire.blur, /blur/)
  assert.deepEqual(await card.boundingBox(), position)
  await leave()
  await page.getByLabel('Ardoise bleue', { exact: true }).check()
  assert.equal(await fit.count(), 0)
})

test('les cadrans restent lisibles avec des colonnes inégales et des cadres libres peu hauts', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1920, height: 924 } })
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{ id: 'board', revision: 1, deleted: false, data: {
      kind: 'board', title: 'Mathématiques', layout: {
        columns: 3, widgets: [
          { id: 'clock', type: 'clock', showSeconds: true, span: 2, frame: { x: 110, y: 150, width: 340, height: 254 } },
          { id: 'timer', type: 'timer', minutes: 3, frame: { x: 530, y: 150, width: 240, height: 239 } }
        ]
      }
    } }]))
  })
  await page.goto(origin + '/carnet/ecran')
  const project = page.getByRole('button', { name: 'Projeter', exact: true })
  const dialog = page.getByRole('dialog')
  await project.click()
  const sizes = await dialog.evaluate(el => ['.module-clock strong', '.timer-dial'].map(selector =>
    getComputedStyle(el.querySelector(selector)!).fontSize))
  assert.equal(sizes[0], sizes[1])
  await dialog.getByRole('button', { name: 'Quitter la projection' }).click()
  await page.getByRole('button', { name: 'Placement libre', exact: true }).click()
  for (const viewport of [{ width: 1920, height: 924 }, { width: 1024, height: 768 }]) {
    await page.setViewportSize(viewport)
    for (const scope of [page.locator('.board-shell'), dialog]) {
      if (scope === dialog) {
        await project.click()
      }
      const timer = scope.locator('.module-timer')
      assert.ok(await timer.evaluate(el => el.scrollHeight <= el.clientHeight + 1 && el.scrollWidth <= el.clientWidth + 1))
      await timer.getByRole('button', { name: 'Ajouter 1 seconde', exact: true }).click()
    }
    await dialog.getByRole('button', { name: 'Quitter la projection' }).click()
  }
})

test('les modules de temps, d’étapes, de groupes et de QR code fonctionnent en projection', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.goto(new URL('/connexion?carnet=local', origin).href)
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.goto(new URL('/carnet/ecran', origin).href)
  for (const name of ['Chronomètre', 'Compte à rebours', 'Étapes', 'QR code', 'Groupes', 'Prochaine séance']) {
    await page.getByRole('button', { name: 'Ajouter un module ' + name, exact: true }).click()
  }
  await page.locator('.widget-rows .module-steps textarea').fill('Lire\nChercher\nComparer')
  await page.locator('.widget-rows .module-qr input[type="url"]').fill('https://example.org/ressource')
  await page.locator('.widget-rows .module-groups textarea').fill('Ada\nBen\nCléo\nDan\nEva')
  await page.locator('.widget-rows .module-groups input[type="number"]').fill('2')
  await page.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await page.getByText('Écran enregistré.').waitFor()
  assert.equal(await page.locator('.board-shell .module-countdown strong').innerText(), '7')
  await page.getByRole('button', { name: 'Projeter' }).click()
  const projection = page.getByRole('dialog')
  assert.equal(await projection.locator('.module-qr svg[role="img"]').count(), 1)
  await projection.getByRole('button', { name: 'Étape suivante' }).click()
  await projection.getByText('Étape 2 sur 3').waitFor()
  await projection.getByRole('button', { name: 'Former les groupes' }).click()
  assert.equal(await projection.locator('.module-groups li').count(), 2)
  await projection.getByRole('button', { name: 'Démarrer le chronomètre' }).click()
  await projection.getByRole('button', { name: 'Mettre en pause' }).waitFor()
  await projection.getByText('Aucune autre séance aujourd’hui.').waitFor()
  await projection.getByRole('button', { name: 'Quitter la projection' }).click()
  await page.getByRole('button', { name: 'Nouveau', exact: true }).click()
  assert.equal(await page.getByText('Abandonner les modifications ?').count(), 0)
})

test('un tirage en classe ne compte pas comme une modification de l’écran', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.goto(new URL('/connexion?carnet=local', origin).href)
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.goto(new URL('/carnet/ecran', origin).href)
  await page.getByRole('button', { name: 'Ajouter un module Tirage au sort' }).click()
  await page.locator('.module-draw textarea').fill('Ocre\nIndigo')
  await page.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await page.getByText('Écran enregistré.').waitFor()
  await page.getByRole('button', { name: 'Projeter' }).click()
  const projection = page.getByRole('dialog')
  await projection.getByRole('button', { name: 'Tirer au sort' }).click()
  await projection.getByText('1 sur 2').waitFor()
  await projection.getByRole('button', { name: 'Quitter la projection' }).click()
  await page.getByRole('button', { name: 'Nouveau', exact: true }).click()
  assert.equal(await page.getByText('Abandonner les modifications ?').count(), 0)
  assert.equal(await page.locator('.board-title h2').innerText(), 'Mon écran')
})

for (const width of [1280, 390]) {
  test(`navigation du carnet à ${width} px`, async (t) => {
    const browser = await chromium.launch({ channel: 'chromium' })
    t.after(() => browser.close())
    const page = await browser.newPage({
      viewport: {
        width,
        height: 844
      }
    })
    await page.goto(new URL('/connexion?carnet=local', origin).href)
    await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
    const toggle = page.getByRole('button', { name: 'Navigation', exact: true })
    const sidebar = page.locator('#carnet-navigation')
    for (const [title, path] of pages) {
      if (width === 390) {
        await toggle.click()
      }
      const link = sidebar.getByRole('link', {
        name: title === 'Mon compte' ? /Carnet local/ : title,
        includeHidden: true
      })
      assert.equal(await link.getAttribute('href'), path)
      await link.click()
      await page.getByRole('heading', { level: 1, name: title, exact: true }).waitFor()
      assert.equal(new URL(page.url()).pathname, path)
      assert.equal(await link.getAttribute('aria-current'), 'page')
      if (width === 390) {
        assert.equal(await toggle.getAttribute('aria-expanded'), 'false')
      }
    }
    const background = (selector: string) =>
      page.locator(selector).evaluate(el => getComputedStyle(el).backgroundColor)
    const transparent = 'rgba(0, 0, 0, 0)'
    await page.mouse.move(0, 0)
    assert.equal(await background('.range [aria-pressed="false"]'), transparent)
    assert.equal(await background('.memo-card .text-button'), transparent)
    assert.equal(await background('.memo-head .icon-button'), transparent)
    assert.notEqual(await background('.today-button'), transparent)
    await page.goBack()
    await page.getByRole('heading', { level: 1, name: 'Mon compte' }).waitFor()
    await page.reload()
    await page.getByRole('heading', { level: 1, name: 'Mon compte' }).waitFor()
    await page.getByText('Version ' + manifest.version, { exact: true }).waitFor()
    await page.goForward()
    await page.getByRole('heading', { level: 1, name: 'Agenda' }).waitFor()
  })
}

test('reconnexion du cahier depuis une fiche et depuis l’espace professeur', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({
    viewport: {
      width: 390,
      height: 844
    }
  })
  const portal = 'https://college.example.invalid/pronote/professeur.html'
  const otherSchool = 'https://lycee.example.invalid/pronote/professeur.html'
  const start = new Date()
  start.setHours(10, 0, 0, 0)
  const record = {
    id: 'cours-test',
    revision: 1,
    deleted: false,
    data: {
      title: 'Mathématiques',
      kind: 'lesson',
      schoolId: 'college',
      schoolPortal: portal,
      start: start.toISOString()
    }
  }
  const windowRequests: {
    action: string
    portal: string
  }[] = []
  let journalAccess: 'editable' | 'locked' | 'unavailable' = 'editable'
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const path = new URL(route.request().url()).pathname
    let body: unknown = {}
    let status = 200
    if (path.endsWith('/auth/me')) {
      body = { email: 'prof@example.invalid' }
    }
    if (path.endsWith('/instance')) {
      body = {
        offer: {
          mode: 'free'
        }
      }
    }
    if (path.endsWith('/items')) {
      body = { items: [{
        ...record,
        data: {
          ...record.data,
          journalAccess
        }
      }] }
    }
    if (path.endsWith('/journal/sync')) {
      body = { provider: 'device', conflicts: 0 }
    }
    if (path.endsWith('/integrations/teacher')) {
      if (route.request().method() === 'GET') {
        body = {
          portal: otherSchool, label: 'Professeur',
          entPortals: [{ id: 'toutatice', name: 'Toutatice · Bretagne', url: 'https://www.toutatice.fr/' }],
          schools: [otherSchool, portal].map(portal => ({ portal, label: 'Professeur' }))
        }
      }
      else {
        const request = route.request().postDataJSON()
        if (request.action === 'read') {
          if (journalAccess === 'locked') {
            body = {
              journalAccess: 'locked',
              categoryState: 'unknown',
              fields: {}
            }
          }
          else if (journalAccess === 'unavailable') {
            body = {
              journalMissing: true,
              fields: { content: { state: 'unavailable' }, homework: { state: 'unavailable' } }
            }
          }
          else {
            status = 409
            body = {
              data: {
                code: 'teacher_login_required',
                portal,
                message: 'Reconnectez votre Espace Professeurs.'
              }
            }
          }
        }
        else {
          windowRequests.push(request)
          status = 400
          body = {
            data: {
              message: 'Action inattendue.'
            }
          }
        }
      }
    }
    return route.fulfill({ status, json: body })
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: /Mathématiques/ }).click()
  const draft = page.getByLabel('Titre de la séance')
  await draft.fill('Préparation conservée')
  const relink = page.getByRole('link', { name: 'Renouveler la connexion' })
  assert.equal(new URL(await relink.getAttribute('href') || '', origin).searchParams.get('etablissement'), portal)
  assert.equal(await draft.inputValue(), 'Préparation conservée')
  await page.goto(origin + '/carnet/pronote')
  await choose(page, 'Établissement', 'Ajouter un établissement…')
  const posted = windowRequests.length
  const modes = page.getByRole('group', { name: 'Mode de connexion' })
  assert.deepEqual(await modes.getByRole('button').allTextContents(), ['QR code', 'Identifiant PRONOTE'])
  await page.setViewportSize({ width: 320, height: 720 })
  await checkNarrowChoices(page.locator('[aria-label="Mode de connexion"]'))
  await page.setViewportSize({ width: 390, height: 844 })
  await page.getByRole('button', { name: 'Scanner le QR' }).waitFor()
  const help = page.getByText('Où trouver mon QR code ?', { exact: true })
  const portalInput = page.getByLabel('Code UAI ou adresse du portail PRONOTE')
  assert.equal(await portalInput.isVisible(), false)
  await help.click()
  await portalInput.fill('0352318E')
  const ownPortal = page.getByRole('link', { name: 'Ouvrir mon portail professeur' })
  assert.equal(await ownPortal.getAttribute('href'), 'https://0352318e.index-education.net/pronote/professeur.html')
  await portalInput.fill('')
  await page.getByRole('combobox', { name: 'Portail de l’établissement' }).click()
  await page.getByRole('searchbox', { name: 'Rechercher · Portail de l’établissement' }).fill('breta')
  await page.getByRole('option', { name: 'Toutatice · Bretagne' }).click()
  const ent = page.getByRole('link', { name: 'Ouvrir mon ENT' })
  assert.equal(await ent.getAttribute('href'), 'https://www.toutatice.fr/')
  assert.equal(await ent.getAttribute('target'), '_blank')
  assert.equal(await portalInput.isVisible(), false)
  await help.click()
  await page.getByRole('button', { name: 'Importer une image' }).waitFor()
  await modes.getByRole('button', { name: 'Identifiant PRONOTE' }).click()
  await page.getByLabel('Mot de passe PRONOTE').waitFor()
  assert.equal(await help.count(), 0)
  await modes.getByRole('button', { name: 'QR code' }).click()
  assert.equal(await modes.getByRole('button', { name: 'QR code' }).getAttribute('aria-pressed'), 'true')
  assert.equal(windowRequests.length, posted)

  journalAccess = 'locked'
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: /Mathématiques/ }).click()
  await page.getByText(/La saisie est indisponible/).waitFor()
  assert.equal(await page.getByText(/type de contenu n’a pas pu être relu/).count(), 0)
  assert.equal(await page.getByRole('link', { name: 'Relier le compte professeur' }).count(), 0)
  journalAccess = 'unavailable'
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: /Mathématiques/ }).click()
  await page.getByText(/Impossible de vérifier le cahier de cette séance/).waitFor()
  assert.equal(await draft.inputValue(), 'Préparation conservée')
  await draft.fill('Préparation de la séance de 14 h 29')
  assert.equal(await draft.inputValue(), 'Préparation de la séance de 14 h 29')
  assert.equal(await page.getByText(/La saisie est indisponible/).count(), 0)
})

test('le carnet distingue la synchronisation en cours, les erreurs et le remplacement du QR', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const portal = 'https://college.example.invalid/pronote/professeur.html'
  const busyMessage = 'Une synchronisation est en cours. Réessayez dans un instant.'
  let blocked = true
  let pinRequired = false
  await page.route(new URL('/api/**', origin).href, (route) => {
    const request = route.request(), path = new URL(request.url()).pathname
    if (request.method() === 'POST' && (path.endsWith('/teacher') || path.endsWith('/refresh'))) {
      return route.fulfill({ status: 409, json: { data: blocked
        ? { code: 'journal_busy', message: busyMessage }
        : { code: 'teacher_login_required', message: 'Reliez le compte professeur.' } } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' },
      '/api/items': { items: [] },
      '/api/integrations/pronote': { connected: true, lastRefresh: Date.now() },
      '/api/integrations/teacher': { portal, schools: [{ portal, label: 'Professeur', challenge: pinRequired ? 'pending' : undefined }] },
      '/api/integrations/journal/sync': { conflicts: 0 }
    }
    return route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: 'Rafraîchir la liste des cours PRONOTE' }).click()
  await page.getByRole('status').filter({ hasText: busyMessage }).waitFor()
  assert.equal(await page.getByRole('alert').count(), 0)

  await page.goto(origin + '/carnet/pronote')
  const refresh = page.getByRole('button', { name: 'Rafraîchir la liste des cours', exact: true })
  await refresh.click()
  const status = page.getByRole('status').filter({ hasText: busyMessage })
  await status.waitFor()
  assert.equal(await status.evaluate(el => el.classList.contains('notice')), true)
  blocked = false
  await refresh.click()
  await page.getByRole('alert').filter({ hasText: 'Reliez le compte professeur.' }).waitFor()
  assert.equal(await status.count(), 0)

  await choose(page, 'Établissement', 'Ajouter un établissement…')
  const active = page.getByRole('button', { name: 'QR code', exact: true })
  for (const colorScheme of ['light', 'dark'] as const) {
    await page.emulateMedia({ colorScheme })
    await page.mouse.move(0, 0)
    const color = () => active.evaluate(el => getComputedStyle(el).backgroundColor)
    const selected = await color()
    await active.hover()
    assert.equal(await color(), selected)
    assert.notEqual(selected, await active.evaluate(el => getComputedStyle(el.parentElement!).backgroundColor))
  }
  await page.setViewportSize({ width: 320, height: 800 })
  const picker = page.getByLabel('Image du QR PRONOTE')
  await picker.setInputFiles({
    name: 'exemple.png', mimeType: 'image/png', buffer: await readFile(new URL('./fixtures/teacher-example.png', import.meta.url))
  })
  const replace = page.getByRole('button', { name: 'Choisir un autre QR' })
  const code = page.getByLabel('Code temporaire du QR')
  await code.fill('1234')
  await active.click()
  assert.equal(await code.inputValue(), '1234')
  assert.equal(await replace.evaluate(el => getComputedStyle(el).borderTopStyle), 'solid')
  await replace.focus()
  await page.keyboard.press('Tab')
  assert.equal(await code.evaluate(el => el === document.activeElement), true)
  blocked = true
  await page.getByRole('button', { name: 'Relier mon compte professeur' }).click()
  await status.waitFor()
  assert.equal(await code.inputValue(), '1234')
  await replace.click()
  await page.getByRole('button', { name: 'Scanner le QR' }).waitFor()
  assert.equal(await code.count(), 0)
  assert.equal(await status.count(), 0)

  pinRequired = true
  await page.goto(origin + '/carnet/pronote?etablissement=' + encodeURIComponent(portal))
  await page.getByLabel('PIN de sécurité du compte PRONOTE').waitFor()
  assert.equal(await active.count(), 0)
  await choose(page, 'Établissement', 'Ajouter un établissement…')
  await active.waitFor()
  await choose(page, 'Établissement', new URL(portal).host)
  await page.getByLabel('PIN de sécurité du compte PRONOTE').waitFor()
  const verify = page.getByRole('button', { name: 'Vérifier le PIN' })
  const restart = page.getByRole('button', { name: 'Recommencer' })
  for (const width of [320, 1280]) {
    await page.setViewportSize({ width, height: 800 })
    const first = (await verify.boundingBox())!, second = (await restart.boundingBox())!
    assert.equal(first.height, second.height)
    assert.equal(first.width, second.width)
    assert.ok(second.x + second.width <= width)
  }
  await restart.click()
  await active.waitFor()
})

test('la fiche affiche les documents PRONOTE et télécharge uniquement sur demande', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.setContent('<p>Fiche de fractions</p>')
  const pdf = await page.pdf()
  const png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGPgUbYAAACmAGj/pA10AAAAAElFTkSuQmCC'
  const documents: Record<string, { bytes?: string, url?: string }> = {
    'Fiche de fractions': { bytes: pdf.toString('base64') },
    'Figure.png': { bytes: png },
    'Exercice.pdf': { bytes: Buffer.from('<html>Exercice</html>').toString('base64') },
    'Ressource': { url: 'https://example.org/ressource' }
  }
  const data = {
    title: 'Fractions', kind: 'lesson', start: new Date().toISOString(),
    attachments: Object.keys(documents).map(name => ({ label: name, providerName: name }))
  }
  let release!: () => void
  const pending = new Promise<void>((resolve) => {
    release = resolve
  })
  let resourceReads = 0
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const request = route.request()
    const path = new URL(request.url()).pathname
    if (path === '/api/integrations/teacher' && request.method() === 'POST') {
      const { name, itemId, action } = request.postDataJSON()
      assert.equal(itemId, 'cours')
      assert.equal(action, 'resource')
      resourceReads++
      await pending
      return route.fulfill({ json: { name, ...documents[name] } })
    }
    const replies: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' },
      '/api/items': { items: [{ id: 'cours', revision: 1, deleted: false, data }] },
      '/api/integrations/teacher': { schools: [] },
      '/api/integrations/pronote': { connected: false }
    }
    return route.fulfill({ json: replies[path] ?? {} })
  })
  let downloads = 0
  page.on('download', () => downloads++)
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: /Fractions/ }).click()
  const row = (name: string) => page.getByRole('article').filter({ has: page.getByText(name, { exact: true }) })
  const view = (name: string) => row(name).getByRole('button', { name: 'Aperçu de ' + name, exact: true }).click()
  const sheet = row('Fiche de fractions')
  const viewer = sheet.locator('iframe[title="Fiche de fractions"]')
  const open = sheet.getByRole('button', { name: 'Ouvrir', exact: true })
  const opened = page.waitForEvent('popup')
  await open.click()
  const tab = await opened
  await tab.getByText('Ouverture du document…').waitFor()
  assert.equal(await tab.evaluate(() => window.opener), null)
  assert.equal(await viewer.count(), 0)
  release()
  const tabViewer = tab.locator('iframe[title="Fiche de fractions"]')
  await tabViewer.waitFor()
  assert.equal(await tab.evaluate(async url => (await (await fetch(url)).blob()).type, (await tabViewer.getAttribute('src'))!), 'application/pdf')
  assert.equal(await viewer.count(), 0)
  await tab.close()

  await page.setViewportSize({ width: 390, height: 844 })
  await view('Fiche de fractions')
  await viewer.waitFor()
  assert.equal(await sheet.getByRole('button', { name: 'Aperçu de Fiche de fractions' }).getAttribute('aria-expanded'), 'true')
  const actions = await sheet.locator('.attachment-actions button').evaluateAll(buttons => buttons.map((button) => {
    const { left, right, y } = button.getBoundingClientRect()
    return { left, right, y }
  }))
  assert.equal(actions.length, 3)
  assert.ok(actions[0]!.left >= 0 && actions[0]!.right <= actions[1]!.left && actions[1]!.right <= actions[2]!.left && actions[2]!.right <= 390)
  assert.ok(Math.abs(actions[1]!.y - actions[2]!.y) <= 1)
  const url = (await viewer.getAttribute('src'))!
  const cached = page.waitForEvent('popup')
  await open.click()
  const cachedTab = await cached
  await cachedTab.locator('iframe').waitFor()
  assert.equal(resourceReads, 2)
  await cachedTab.close()
  assert.equal(downloads, 0)
  const download = page.waitForEvent('download')
  await sheet.getByRole('link', { name: 'Télécharger' }).click()
  assert.deepEqual(await readFile((await (await download).path())!), pdf)

  await view('Figure.png')
  const figure = row('Figure.png').getByRole('img', { name: 'Figure.png' })
  await figure.evaluate(image => (image as HTMLImageElement).decode())
  assert.equal(await viewer.count(), 0)
  assert.equal(await page.evaluate(url => fetch(url).then(() => true, () => false), url), false)
  await view('Exercice.pdf')
  await row('Exercice.pdf').getByText(/ne dispose pas d’un aperçu/).waitFor()
  assert.equal(await row('Exercice.pdf').getByRole('link', { name: 'Télécharger' }).getAttribute('download'), 'Exercice.pdf')
  const unsupported = page.waitForEvent('popup')
  await row('Exercice.pdf').getByRole('button', { name: 'Ouvrir', exact: true }).click()
  const fileTab = await unsupported
  assert.equal(await fileTab.getByRole('link', { name: 'Télécharger Exercice.pdf' }).getAttribute('download'), 'Exercice.pdf')
  assert.equal(await fileTab.locator('iframe').count(), 0)
  await fileTab.close()
  await page.context().route(documents.Ressource!.url!, route => route.fulfill({ contentType: 'text/html', body: 'Activité' }))
  const external = page.waitForEvent('popup')
  await row('Ressource').getByRole('button', { name: 'Ouvrir', exact: true }).click()
  const linkTab = await external
  await linkTab.waitForURL(documents.Ressource!.url!)
  await linkTab.close()
  await view('Ressource')
  assert.equal(await row('Ressource').getByRole('link', { name: 'Ouvrir le lien du cours' }).getAttribute('href'), documents.Ressource?.url)

  await page.evaluate(() => Object.defineProperty(navigator, 'pdfViewerEnabled', { value: false }))
  await view('Fiche de fractions')
  await sheet.getByText(/lecteur PDF.*indisponible/).waitFor()
  assert.equal(await viewer.count(), 0)
  assert.equal(downloads, 1)
  await page.evaluate(() => {
    window.open = () => null
  })
  await open.click()
  await page.getByRole('alert').filter({ hasText: 'Autorisez l’ouverture d’un nouvel onglet' }).waitFor()
})

test('le choix de vue du compte se retrouve dans les exports de l’agenda', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.goto(new URL('/connexion?carnet=local', origin).href)
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  // Stagger the bell times so a separate row for every minute would spill into several pages.
  await page.evaluate(() => {
    const rows = Array.from({ length: 35 }, (_, i) => {
      const weekday = Math.floor(i / 7)
      const start = new Date(2026, 10, 16 + weekday, 8 + i % 7, 5 + weekday * 3)
      return {
        id: 'seance-' + i,
        revision: 1,
        deleted: false,
        data: {
          kind: 'lesson',
          title: 'Mathématiques',
          group: '6e A',
          location: 'Salle 203',
          start: start.toISOString(),
          end: new Date(+start + 50 * 60_000).toISOString(),
          content: 'Recherche en binôme, puis correction.',
          homework: 'Reprendre le dernier exercice.'
        }
      }
    })
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify(rows))
  })
  await page.goto(new URL('/carnet/compte', origin).href)
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  await page.goto(new URL('/carnet', origin).href)
  await page.getByRole('region', { name: 'Emploi du temps hebdomadaire' }).waitFor()
  await page.getByLabel('Aller à une date').fill('2026-11-19')
  for (const [view, name] of [['Semaine', 'semaine-2026-11-16'], ['Jour', 'jour-2026-11-19']]) {
    await page.getByRole('button', { name: view, exact: true }).click()
    const lessons = page.getByRole('button', { name: /Mathématiques/ })
    await lessons.first().waitFor()
    assert.equal(await lessons.count(), view === 'Semaine' ? 35 : 7)
    const exportButton = page.getByRole('button', { name: 'Ouvrir l’agenda en PDF dans un nouvel onglet' })
    assert.equal(await exportButton.innerText(), '')
    const [tab] = await Promise.all([page.waitForEvent('popup'), exportButton.click()])
    const viewer = tab.locator('iframe')
    await viewer.waitFor()
    const file = await tab.evaluate(async (url) => {
      const blob = await (await fetch(url)).blob()
      return { type: blob.type, bytes: Array.from(new Uint8Array(await blob.arrayBuffer())) }
    }, (await viewer.getAttribute('src'))!)
    assert.equal(await tab.title(), 'cafe-latte-' + name + '.pdf')
    assert.equal(file.type, 'application/pdf')
    const bytes = Buffer.from(file.bytes)
    await tab.close()
    assert.equal(bytes.subarray(0, 5).toString(), '%PDF-')
    assert.equal(bytes.toString('latin1').match(/\/Type\s*\/Page\b/g)?.length, 1)
  }
})

test('les filtres partagent une ligne ou un dialogue selon la largeur disponible', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({
    viewport: {
      width: 1280,
      height: 900
    }
  })
  const schools = ['https://college-a.example.invalid/pronote', 'https://college-b.example.invalid/pronote']
  await page.addInitScript(([a, b]) => {
    const start = new Date()
    start.setHours(10, 0, 0, 0)
    localStorage.setItem('cafe-latte.mode', 'local')
    const rows = [[a, '6e 2'], [a, '5e 1'], [b, '4e 3']].map(([schoolPortal, group], i) => ({
      id: 'cours-' + i,
      revision: 1,
      deleted: false,
      data: {
        title: 'Maths ' + group,
        kind: 'lesson',
        schoolPortal,
        group,
        start: start.toISOString()
      }
    }))
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify(rows))
  }, schools)
  await page.goto(origin + '/carnet')
  const school = page.getByRole('combobox', { name: 'Établissement', exact: true })
  const group = page.getByRole('combobox', { name: 'Classe', exact: true })
  const filters = page.getByRole('button', { name: /^Filtres/ })
  await group.waitFor()
  assert.ok(Math.abs((await school.boundingBox())!.y - (await group.boundingBox())!.y) <= 2)
  await choose(page, 'Établissement', new URL(schools[0]!).host)
  await choose(page, 'Classe', '6e 2')
  assert.equal(await page.locator('.timeline-row').count(), 1)
  await page.setViewportSize({ width: 320, height: 850 })
  await filters.click()
  const dialog = page.getByRole('dialog', { name: 'Filtres de l’agenda' })
  assert.equal(await group.innerText(), '6e 2')
  await choose(page, 'Établissement', new URL(schools[1]!).host)
  assert.equal(await group.innerText(), 'Toutes les classes')
  await group.click()
  const search = page.getByRole('searchbox', { name: 'Rechercher · Classe' })
  await search.fill('inconnue')
  await page.getByRole('option', { name: 'Aucun résultat.' }).waitFor()
  await search.press('Escape')
  await dialog.waitFor()
  await group.click()
  const list = page.getByRole('listbox')
  assert.deepEqual(await list.getByRole('option').allTextContents(), ['Toutes les classes', '4e 3'])
  await list.getByRole('option', { name: '4e 3' }).click()
  await dialog.getByRole('button', { name: 'Voir l’agenda' }).click()
  assert.match(await filters.innerText(), /4e 3/)
  assert.equal(await filters.evaluate(el => el === document.activeElement), true)
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true)
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  await filters.click()
  await dialog.getByRole('button', { name: 'Réinitialiser' }).click()
  await page.keyboard.press('Escape')
  await dialog.waitFor({ state: 'hidden' })
  await page.setViewportSize({ width: 1280, height: 900 })
  assert.equal(await school.innerText(), 'Tous les établissements')
  assert.equal(await group.innerText(), 'Toutes les classes')
})

test('chaque contenu conserve son type après modification, suppression et réouverture', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const ids = ['cours', 'tp']
  const keys = ids.map(lessonCategoryKey)
  await page.addInitScript(({ ids, keys }) => {
    localStorage.setItem('cafe-latte.mode', 'local')
    if (localStorage.getItem('cafe-latte.local.v1')) {
      return
    }
    const start = new Date()
    start.setHours(10, 10, 0, 0)
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{ id: 'multi', revision: 1, deleted: false, data: {
      kind: 'lesson', title: 'Mathématiques 4D', start: start.toISOString(), end: new Date(+start + 3600000).toISOString(),
      contentId: ids[0], content: 'Lire.', lessonTitle: 'Notion',
      additionalContents: [{ id: ids[1], title: 'Atelier', ops: [{ insert: 'Construire.\n' }], attachments: [] }],
      lessonCategories: [{ key: keys[0], title: 'Notion', name: 'Cours' }, { key: keys[1], title: 'Atelier', name: 'Travaux pratiques' }]
    } }]))
  }, { ids, keys })
  await page.goto(origin + '/carnet')
  const open = page.getByRole('button', { name: /Mathématiques 4D/ }).first()
  await open.click()
  const dialog = page.getByRole('dialog')
  assert.equal(await dialog.getByLabel('Titre du contenu 1').inputValue(), 'Notion')
  assert.equal(await dialog.getByLabel('Texte du contenu 1').innerText(), 'Lire.')
  assert.equal(await chosen(dialog, 'Type du contenu 2'), 'Travaux pratiques')
  await choose(dialog, 'Type du contenu 2', 'Devoir sur table')
  const add = dialog.getByRole('button', { name: 'Ajouter un contenu' })
  assert.ok(await add.evaluate(el => el.clientWidth < el.parentElement!.clientWidth * 0.75))
  const labels = await dialog.locator('.content-fields label, .prose-label').evaluateAll(elements =>
    elements.map(el => [getComputedStyle(el).fontSize, getComputedStyle(el).fontWeight].join(' ')))
  assert.equal(new Set(labels).size, 1)
  await add.click()
  await dialog.getByLabel('Titre du contenu 3').fill('Bilan')
  await choose(dialog, 'Type du contenu 3', 'Travaux dirigés')
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await dialog.waitFor({ state: 'hidden' })
  await open.click()
  assert.equal(await chosen(dialog, 'Type du contenu 1'), 'Cours')
  assert.equal(await chosen(dialog, 'Type du contenu 2'), 'Devoir sur table')
  assert.equal(await chosen(dialog, 'Type du contenu 3'), 'Travaux dirigés')
  const remove = dialog.getByRole('button', { name: 'Retirer ce contenu' })
  assert.equal(await remove.first().evaluate(el => getComputedStyle(el).color), await dialog.getByRole('button', { name: 'Supprimer', exact: true }).evaluate(el => getComputedStyle(el).color))
  await remove.first().click()
  assert.equal(await chosen(dialog, 'Type du contenu 1'), 'Devoir sur table')
  await remove.first().click()
  assert.equal(await remove.count(), 0)
  assert.equal(await dialog.getByLabel('Titre de la séance').inputValue(), 'Bilan')
  assert.equal(await chosen(dialog, 'Type de contenu'), 'Travaux dirigés')
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await dialog.waitFor({ state: 'hidden' })
  await open.click()
  assert.equal(await chosen(dialog, 'Type de contenu'), 'Travaux dirigés')
})

test('seul le cahier s’ouvre par défaut et les autres volets de cours retiennent le choix du navigateur', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 320, height: 700 } })
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([8, 9, 10].map(hour => ({
      id: 'lesson-' + hour, revision: 1, deleted: false,
      data: {
        kind: 'lesson', title: 'Mathématiques ' + hour, group: '4D', reminderMinutes: 15,
        start: new Date(new Date().setHours(hour, 0, 0, 0)).toISOString(),
        todos: [{ id: 'copies', text: 'Photocopier les figures', done: false }],
        assignments: [{ text: 'Exercice 2' }]
      }
    }))))
  })
  await page.goto(origin + '/carnet')
  const dialog = page.getByRole('dialog')
  const toggle = (name: RegExp) => dialog.getByRole('button', { name })
  const lesson = (hour: number) => page.locator('[data-lesson-id="lesson-' + hour + '"]')
  await lesson(9).click()
  await dialog.waitFor()
  const expanded = () => dialog.locator('h3 button[aria-expanded=true] span').allTextContents()
  assert.deepEqual(await expanded(), ['Cahier de textes'])
  assert.equal(await dialog.locator('h3 button[aria-expanded=false]').count(), 5)
  await toggle(/^À préparer/).press('Space')
  await toggle(/^Travail à faire/).press('Enter')
  await toggle(/^Calendrier et rappel/).click()
  await toggle(/^Séance précédente/).click()
  await toggle(/^Cahier de textes/).click()
  assert.equal(await dialog.getByRole('button', { name: 'Copier le contenu' }).count(), 0)
  await dialog.getByRole('button', { name: 'Fermer', exact: true }).click()
  await page.reload()
  await lesson(10).click()
  await dialog.waitFor()
  assert.equal((await expanded()).length, 5)
  assert.equal(await toggle(/^Visibilité/).getAttribute('aria-expanded'), 'false')
  const work = dialog.getByRole('textbox', { name: 'Devoir 1', exact: true })
  await work.fill('Exercice 3')
  await toggle(/^Travail à faire/).click()
  assert.equal(await work.isVisible(), false)
  await toggle(/^Travail à faire/).click()
  assert.equal(await work.inputValue(), 'Exercice 3')
  const text = dialog.getByRole('textbox', { name: 'Contenu de la séance' })
  await text.fill('Triangles')
  await toggle(/^Cahier de textes/).click()
  await toggle(/^Cahier de textes/).click()
  assert.equal(await text.innerText(), 'Triangles')
  assert.ok(await dialog.locator('.entry-form').evaluate(form => form.scrollWidth <= form.clientWidth))
  // Invalid controls must stay reachable when the panel has been folded since editing.
  const journal = dialog.getByRole('region', { name: 'Cahier de textes' })
  await journal.getByRole('button', { name: 'Ajouter un lien' }).click()
  await journal.getByLabel('Nom du document').fill('Chapitre')
  const url = journal.getByLabel('Adresse du lien')
  await url.fill('adresse incomplète')
  await toggle(/^Cahier de textes/).click()
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await url.waitFor()
  assert.ok(await url.evaluate(input => input === document.activeElement))
})

test('la fiche distingue le créneau PRONOTE, le cahier et la préparation personnelle', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.addInitScript(() => {
    const start = new Date()
    start.setHours(9, 0, 15, 123)
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify(['Lié', 'Verrouillé', 'Local'].map((title, i) => ({
      id: 'cours-' + i,
      revision: 1,
      deleted: false,
      data: {
        kind: 'lesson',
        title,
        group: '4D',
        location: 'B12',
        start: start.toISOString(),
        end: new Date(+start + 3600000).toISOString(),
        lessonTitle: 'Calcul',
        content: 'Fractions',
        ...(i < 2 && { fromFeed: true, journalAccess: i === 0 ? 'editable' : 'locked' })
      }
    }))))
  })
  await page.goto(origin + '/carnet')
  for (const title of ['Lié', 'Verrouillé', 'Local']) {
    await page.getByRole('button', { name: new RegExp(title) }).click()
    const dialog = page.getByRole('dialog')
    if (title === 'Lié') {
      await dialog.getByRole('button', { name: 'Calendrier et rappel' }).click()
      await dialog.getByRole('button', { name: 'À préparer' }).click()
      await dialog.getByRole('button', { name: 'Travail à faire' }).click()
    }
    const locked = title === 'Verrouillé'
    assert.equal(await dialog.getByLabel('Titre de la séance').isEditable(), !locked)
    assert.equal(await dialog.getByRole('combobox', { name: 'Type de contenu' }).isEnabled(), !locked)
    const content = dialog.getByRole('textbox', { name: 'Contenu de la séance' })
    await content.waitFor()
    assert.equal(await content.getAttribute('contenteditable'), String(!locked))
    assert.equal(await dialog.getByRole('button', { name: 'Ajouter un devoir' }).count(), locked ? 0 : 1)
    if (title === 'Local') {
      await dialog.getByRole('button', { name: 'Ajouter un contenu' }).click()
      await dialog.getByLabel('Titre du contenu 2').fill('Exercices')
      await dialog.getByRole('textbox', { name: 'Texte du contenu 2' }).fill('Comparer deux fractions.')
      await dialog.getByRole('button', { name: 'Ajouter un devoir' }).click()
      await dialog.getByLabel('Devoir 1', { exact: true }).fill('Finir la fiche.')
      await dialog.getByLabel('Échéance', { exact: true }).fill('2026-11-27')
      for (const label of ['Matière ou intitulé du cours', 'Début', 'Fin', 'Classe', 'Salle']) {
        assert.equal(await dialog.getByLabel(label, { exact: true }).isEditable(), true)
      }
    }
    else {
      assert.equal(await dialog.locator('input[type="datetime-local"]').count(), 0)
      assert.deepEqual(await dialog.locator('dl dd').allTextContents().then(values => values.slice(-2)), ['4D', 'B12'])
      await dialog.getByLabel('Tâche à préparer').fill('Prendre les compas')
      await choose(dialog, 'Rappel du calendrier', '15 minutes avant')
    }
    await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
    await dialog.waitFor({ state: 'hidden' })
  }
  const rows = await page.evaluate(() => JSON.parse(localStorage.getItem('cafe-latte.local.v1')!))
  const local = rows.find((row: {
    data: {
      title: string
    }
  }) => row.data.title === 'Local').data
  assert.equal(local.additionalContents[0].title, 'Exercices')
  assert.equal(local.additionalContents[0].ops[0].insert.trim(), 'Comparer deux fractions.')
  assert.deepEqual(local.assignments.map((w: {
    text: string
    due: string
  }) => [w.text, w.due]), [['Finir la fiche.', '2026-11-27']])
  for (const { data } of rows.filter((row: {
    data: {
      fromFeed?: boolean
    }
  }) => row.data.fromFeed)) {
    assert.match(data.start, /:15\.123Z$/)
    assert.equal(data.todos[0].text, 'Prendre les compas')
    assert.equal(data.reminderMinutes, 15)
    assert.equal(data.content, 'Fractions')
  }
})

test('une interruption de l’instance conserve l’agenda et autorise une nouvelle tentative', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.clock.install()
  let interrupted = true
  const requests: string[] = []
  await page.route(new URL('/api/**', origin).href, async (route) => {
    requests.push(route.request().method())
    if (interrupted) {
      return route.abort('connectionrefused')
    }
    const path = new URL(route.request().url()).pathname
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'test@example.invalid' },
      '/api/items': { items: [] },
      '/api/integrations/teacher': { label: '', schools: [] },
      '/api/integrations/pronote': { connected: false },
      '/api/integrations/journal/sync': { conflicts: 0 }
    }
    await route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(new URL('/carnet', origin).href)
  await page.getByRole('alert').filter({ hasText: 'serveur du carnet' }).waitFor()
  assert.equal(new URL(page.url()).pathname, '/carnet')
  interrupted = false
  await page.getByRole('button', { name: 'Réessayer' }).click()
  const connect = page.getByRole('button', { name: 'Relier mon compte professeur pour importer mes cours' })
  await connect.waitFor()
  for (const width of [390, 1280]) {
    await page.setViewportSize({ width, height: 844 })
    const button = await connect.boundingBox()
    const agenda = await page.locator('.agenda-layout').boundingBox()
    assert.ok(button && agenda && agenda.y - button.y - button.height >= 15)
  }
  interrupted = true
  const refresh = page.getByRole('button', { name: 'Actualiser le carnet' })
  await refresh.click()
  await page.getByRole('alert').filter({ hasText: 'serveur du carnet' }).waitFor()
  assert.doesNotMatch(await page.locator('main').innerText(), /Failed to fetch/)
  interrupted = false
  requests.length = 0
  await page.getByRole('button', { name: 'Vérifier la connexion' }).click()
  await page.getByRole('status').filter({ hasText: 'Connexion rétablie' }).waitFor()
  assert.deepEqual(requests, ['GET'])
  interrupted = true
  await page.clock.fastForward(120_000)
  await page.getByRole('alert').filter({ hasText: 'serveur du carnet' }).waitFor()
  interrupted = false
  await page.clock.fastForward(120_000)
  await page.getByRole('alert').waitFor({ state: 'hidden' })
})

test('une réponse perdue conserve la fiche, le brouillon et la position de synchronisation', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const start = new Date()
  start.setHours(9, 0, 0, 0)
  const manual = {
    id: 'cours-personnel', revision: 1, deleted: false,
    data: { kind: 'lesson', title: 'Cours personnel', start: start.toISOString() }
  }
  const ids: string[] = [], positions: number[] = []
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const request = route.request(), url = new URL(request.url())
    if (url.pathname.startsWith('/api/items/') && request.method() === 'PUT') {
      ids.push(url.pathname)
      assert.equal(request.postDataJSON().baseRevision, 0)
      if (ids.length === 1) {
        return route.abort('failed')
      }
      return route.fulfill({ json: { item: { id: url.pathname.split('/').pop(), data: request.postDataJSON().data, revision: 1, deleted: false } } })
    }
    if (url.pathname === '/api/items') {
      const after = Number(url.searchParams.get('after'))
      positions.push(after)
      return route.fulfill({ json: { items: after ? [] : [manual], cursor: 23 } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'essai@example.invalid' },
      '/api/integrations/teacher': { label: '', schools: [] },
      '/api/integrations/pronote': { connected: false },
      '/api/integrations/journal/sync': { conflicts: 0 }
    }
    return route.fulfill({ json: responses[url.pathname] ?? {} })
  })
  await page.goto(origin + '/carnet')
  const dialog = page.getByRole('dialog')
  await page.getByRole('button', { name: /Cours personnel/ }).first().click()
  assert.equal(await dialog.getByText('Envoyer vers PRONOTE').count(), 0)
  await dialog.getByRole('button', { name: 'Fermer', exact: true }).click()
  const add = page.getByRole('button', { name: 'Ajouter', exact: true }).first()
  await add.click()
  await dialog.getByRole('button', { name: 'Événement', exact: true }).click()
  await dialog.getByLabel('Titre', { exact: true }).fill('Conseil de contrôle')
  const leaving = page.getByRole('dialog', { name: 'Quitter la fiche ?' })
  await dialog.getByRole('button', { name: 'Fermer', exact: true }).first().click()
  await leaving.getByRole('button', { name: 'Continuer la saisie' }).click()
  await leaving.waitFor({ state: 'hidden' })
  assert.equal(await dialog.isVisible(), true)
  await dialog.getByRole('button', { name: 'Fermer', exact: true }).click()
  await leaving.getByRole('button', { name: 'Quitter', exact: true }).click()
  await dialog.waitFor({ state: 'hidden' })
  await page.reload()
  await add.click()
  assert.equal(await dialog.getByLabel('Titre', { exact: true }).inputValue(), 'Conseil de contrôle')
  const save = dialog.getByRole('button', { name: 'Enregistrer', exact: true })
  await save.click()
  await dialog.getByRole('alert').waitFor()
  await save.click()
  await dialog.waitFor({ state: 'hidden' })
  assert.equal(ids.length, 2)
  assert.equal(ids[0], ids[1])
  positions.length = 0
  const refresh = page.waitForResponse(r => new URL(r.url()).pathname === '/api/items')
  await page.getByRole('button', { name: 'Actualiser le carnet' }).click()
  await refresh
  assert.equal(positions[0], 23)
  await add.click()
  assert.equal(await dialog.getByLabel('Matière ou intitulé du cours').inputValue(), '')
})

test('le pense-bête et les liens vides centrent chaque pictogramme dans sa vignette', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.goto(origin + '/connexion?carnet=local')
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.waitForURL(origin + '/carnet')

  for (const [route, titles] of [
    ['/carnet/notes', ['Rien en attente.', 'Aucune note pour l’instant.']],
    ['/carnet/liens', ['Aucun lien pour l’instant.']]
  ] as const) {
    await page.goto(origin + route)
    for (const title of titles) {
      const message = page.locator('.sheet-empty').filter({ has: page.getByText(title, { exact: true }) })
      const tile = message.locator('[aria-hidden="true"]').first()
      await tile.waitFor()
      const frame = await tile.boundingBox()
      const icon = await tile.locator('svg').boundingBox()
      assert.ok(frame && icon && icon.width > 0 && icon.height > 0)
      assert.ok(Math.abs(frame.x + frame.width / 2 - (icon.x + icon.width / 2)) < 1, title)
      assert.ok(Math.abs(frame.y + frame.height / 2 - (icon.y + icon.height / 2)) < 1, title)
    }
  }

  await page.getByRole('button', { name: 'Lien', exact: true }).click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Nom du lien').fill('Ressource')
  await dialog.getByLabel('Adresse du site').fill('https://example.org')
  await checkSaveActions(dialog)
  await dialog.getByRole('button', { name: 'Enregistrer' }).click()
  await page.getByRole('link', { name: /Ressource/ }).waitFor()
  assert.equal(await page.getByText('Aucun lien pour l’instant.').count(), 0)
  await page.getByRole('button', { name: 'Supprimer Ressource' }).click()
  await page.getByText('Aucun lien pour l’instant.').waitFor()
})

test('une règle masque les séances du même intitulé dans un seul établissement', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  const school = 'https://ecole.example/pronote/professeur.html'
  const title = 'Collège Létot - Bayeux'
  await page.goto(origin + '/connexion?carnet=local')
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.waitForURL(origin + '/carnet')
  await page.evaluate(({ school, title }) => {
    const rows = [school, school, 'https://autre.example/pronote/professeur.html'].map((portal, index) => {
      const start = new Date()
      start.setHours(9 + index, 0, 0, 0)
      return { id: crypto.randomUUID(), revision: 1, deleted: false, data: {
        kind: 'lesson', title, schoolPortal: portal, start: start.toISOString(), hidden: index === 1
      } }
    })
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify(rows))
  }, { school, title })
  await page.reload()
  const lessons = page.locator('.timeline-row').filter({ hasText: title })
  const eye = page.getByRole('button', { name: 'Afficher les cours masqués' })
  await lessons.first().click()
  const dialog = page.getByRole('dialog')
  const rule = dialog.getByRole('checkbox', { name: /Masquer tous les cours/ })
  await dialog.getByText('Visibilité', { exact: true }).click()
  const occurrence = dialog.getByRole('checkbox', { name: 'Masquer ce cours de l’agenda', exact: true })
  await occurrence.check()
  await occurrence.uncheck()
  assert.ok(await occurrence.isVisible(), 'Modifier le masquage individuel laisse le volet ouvert')
  await rule.check()
  await page.waitForFunction(() => JSON.parse(localStorage.getItem('cafe-latte.local.v1')!).some((r: { id: string }) => r.id === '5c6f0453-c970-8a60-b451-65a7fbcfc7b7'))
  await dialog.getByRole('button', { name: 'Fermer', exact: true }).click()
  assert.equal(await lessons.count(), 1)
  await page.reload()
  await lessons.first().waitFor()
  assert.equal(await lessons.count(), 1)
  await eye.click()
  assert.equal(await eye.getAttribute('aria-pressed'), 'true')
  assert.equal(await lessons.count(), 3)
  assert.equal(await page.getByText('Cours masqué', { exact: true }).count(), 2)
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  assert.equal(await page.locator('.period').filter({ hasText: title }).count(), 3)
  await eye.click()
  assert.equal(await page.locator('.period').filter({ hasText: title }).count(), 1)
  await eye.click()
  await page.getByRole('button', { name: 'Jour', exact: true }).click()
  await lessons.first().click()
  await rule.uncheck()
  await dialog.getByRole('button', { name: 'Fermer', exact: true }).click()
  await eye.click()
  assert.equal(await lessons.count(), 2)
})

test('une sauvegarde se restaure en local et se télécharge avec ses documents', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.goto(origin + '/connexion?carnet=local')
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  // The public footer also links to the local notebook: wait for the notebook's own navigation.
  await page.waitForURL(origin + '/carnet')
  await page.getByRole('link', { name: /Carnet local/ }).click()
  const panel = page.locator('section').filter({ has: page.getByRole('heading', { name: 'Sauvegarde du carnet' }) }).last()
  const input = panel.locator('input[type=file]')
  const buffer = await readFile(new URL('./fixtures/notebook-v1.json', import.meta.url))
  const file = { name: 'archive.json', mimeType: 'application/json', buffer }
  const archive = JSON.parse(buffer.toString())
  const damaged = { ...archive, files: {} }
  await input.setInputFiles({ ...file, buffer: Buffer.from(JSON.stringify(damaged)) })
  await panel.getByRole('alert').waitFor()
  assert.equal(await page.evaluate(() => localStorage.getItem('cafe-latte.local.v1')), null)
  for (const count of [5, 0]) {
    await input.setInputFiles(file)
    await panel.getByRole('button', { name: 'Restaurer dans ce carnet' }).click()
    await panel.getByRole('status').filter({ hasText: 'Fiches restaurées : ' + count }).waitFor()
  }
  const ready = page.waitForEvent('download')
  await panel.getByRole('button', { name: 'Sauvegarder', exact: true }).click()
  const download = await ready
  const copy = JSON.parse(await readFile((await download.path())!, 'utf8'))
  assert.deepEqual(copy, archive)
})

test('la restauration ignore les fichiers des séances effacées en fin d’année', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const buffer = await readFile(new URL('./fixtures/notebook-v1.json', import.meta.url))
  const archive = JSON.parse(buffer.toString())
  const cleared = { id: archive.items[0].id, revision: 3, deleted: true, data: { kind: 'note', title: 'Fiche effacée', annualReset: true } }
  let uploads = 0
  let ids: string[] = []
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const path = new URL(route.request().url()).pathname
    if (path === '/api/files') {
      uploads++
      return route.fulfill({ status: 503, json: {} })
    }
    if (path === '/api/items/restore') {
      ids = route.request().postDataJSON().items.map((item: { id: string }) => item.id)
      return route.fulfill({ json: { restored: ids.length, erased: 0 } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' },
      '/api/items': { items: [cleared] },
      '/api/integrations/teacher': { schools: [] },
      '/api/billing': { enabled: false }
    }
    await route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet/compte')
  const panel = page.locator('#sauvegarde')
  await panel.locator('input[type=file]').setInputFiles({ name: 'archive.json', mimeType: 'application/json', buffer })
  await panel.getByRole('button', { name: 'Restaurer dans ce carnet' }).click()
  await panel.getByRole('status').filter({ hasText: 'Fiches restaurées : 4. Déjà présentes : 0. Non restaurées car effacées à la fin de l’année scolaire : 1.' }).waitFor()
  assert.deepEqual(ids, archive.items.slice(1).map((item: { id: string }) => item.id))
  assert.equal(uploads, 0)
})

test('le fichier d’un brouillon est repris puis transféré à l’enregistrement', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const bytes = Buffer.from('Fiche fractions\n')
  const { createHash } = await import('node:crypto')
  const id = createHash('sha256').update(bytes).digest('hex')
  let uploads = 0
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const request = route.request(), path = new URL(request.url()).pathname
    if (path === '/api/files') {
      uploads++
      assert.deepEqual(request.postDataBuffer(), bytes)
      return route.fulfill({ json: { id } })
    }
    if (path.startsWith('/api/items/')) {
      const data = request.postDataJSON().data
      assert.deepEqual(data.attachments, [{ label: 'fiche.txt', fileId: id }])
      return route.fulfill({ json: { item: { id: path.split('/').pop(), data, revision: 1, deleted: false } } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' },
      '/api/items': { cursor: 1, items: [] },
      '/api/integrations/teacher': { schools: [] },
      '/api/integrations/pronote': { connected: false },
      '/api/integrations/journal/sync': { conflicts: 0 }
    }
    await route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet')
  const add = page.getByRole('button', { name: 'Ajouter', exact: true })
  const dialog = page.getByRole('dialog')
  await add.click()
  await dialog.getByLabel('Matière ou intitulé du cours').fill('Préparation locale')
  await dialog.locator('input[type=file]').first().setInputFiles({ name: 'fiche.txt', mimeType: 'text/plain', buffer: bytes })
  await dialog.getByText('fiche.txt', { exact: true }).waitFor()
  assert.equal(uploads, 0)
  await page.reload()
  await add.click()
  await dialog.getByText('fiche.txt', { exact: true }).waitFor()
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await dialog.waitFor({ state: 'hidden' })
  assert.equal(uploads, 1)
})

test('la première carte du compte annonce le résultat de la vérification du paiement', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  let release!: () => void
  const waiting = new Promise<void>((resolve) => {
    release = resolve
  })
  let refresh = 0
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const path = new URL(route.request().url()).pathname
    if (path === '/api/billing/refresh') {
      assert.equal(route.request().method(), 'POST')
      await waiting
      refresh++
      if (refresh === 2) {
        return route.fulfill({ status: 503, json: { message: 'Vérification indisponible.' } })
      }
      return route.fulfill({ json: { enabled: true, active: refresh === 3 } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' },
      '/api/items': { items: [] },
      '/api/integrations/teacher': { schools: [] },
      '/api/integrations/pronote': { connected: false },
      '/api/billing': { enabled: true, active: false }
    }
    await route.fulfill({ json: responses[path] ?? {} })
  })

  await page.goto(new URL('/carnet/compte', origin).href)
  const card = page.getByRole('region', { name: 'Abonnement' })
  const verify = card.getByRole('button', { name: 'Vérifier le paiement' })
  await verify.waitFor()
  await page.getByText('Version ' + manifest.version, { exact: true }).waitFor()
  assert.equal(await page.locator('.account-card h2').first().innerText(), 'Abonnement')
  await verify.click()
  try {
    assert.ok(await card.getByRole('button', { name: 'Vérification en cours…' }).isDisabled())
  }
  finally {
    release()
  }
  await card.getByRole('status').filter({ hasText: 'Aucun abonnement actif trouvé' }).waitFor()
  await verify.click()
  await card.getByRole('alert').waitFor()
  await verify.click()
  await card.getByRole('status').filter({ hasText: 'Votre abonnement est actif.' }).waitFor()
  await card.getByRole('button', { name: 'Gérer l’abonnement' }).waitFor()
  assert.equal(await card.getByRole('alert').count(), 0)
  assert.equal(await verify.count(), 0)

  await page.route(new URL('/api/billing', origin).href, route => route.fulfill({
    json: { enabled: false, active: true, exempt: true }
  }))
  await page.reload()
  await card.getByRole('status').filter({ hasText: 'Accès offert par ce serveur.' }).waitFor()
  assert.equal(await card.getByRole('button').count(), 0)
})

test('un dimanche masqué ouvre la semaine suivante et permet de revenir à la semaine précédente', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris' })
  await page.clock.setFixedTime(new Date('2026-12-06T15:00:00+01:00'))
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.agenda.range', 'week')
    localStorage.setItem('cafe-latte.agenda.hide-empty-weekends', 'true')
  })
  await page.goto(origin + '/carnet')
  const grid = page.getByRole('region', { name: 'Emploi du temps hebdomadaire' })
  const date = page.getByLabel('Aller à une date')
  await grid.getByRole('button', { name: 'lun. 7', exact: true }).waitFor()
  await page.getByRole('button', { name: 'Mois suivant' }).click()
  await page.getByRole('heading', { name: 'janvier 2027' }).waitFor()
  await page.getByRole('button', { name: 'Aujourd’hui', exact: true }).click()
  await page.getByRole('heading', { name: 'décembre 2026' }).waitFor()
  assert.equal(await date.inputValue(), '2026-12-07')
  await page.getByRole('button', { name: 'Ajouter', exact: true }).first().click()
  const dialog = page.getByRole('dialog')
  assert.match(await dialog.getByLabel('Début', { exact: true }).inputValue(), /^2026-12-07T/)
  await page.keyboard.press('Escape')
  await dialog.waitFor({ state: 'hidden' })
  await page.getByRole('button', { name: 'Période précédente' }).click()
  assert.equal(await date.inputValue(), '2026-11-30')
  await date.fill('2026-12-06')
  await grid.getByRole('button', { name: 'lun. 30', exact: true }).waitFor()
  assert.equal(await date.inputValue(), '2026-12-06')
  await page.getByRole('button', { name: 'Aujourd’hui', exact: true }).click()
  assert.equal(await date.inputValue(), '2026-12-07')
  await page.getByRole('button', { name: 'Jour', exact: true }).click()
  assert.equal(await date.inputValue(), '2026-12-06')
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  const hide = page.getByLabel('Masquer les jours de week-end libres toute l’année')
  await hide.uncheck()
  assert.equal(await date.inputValue(), '2026-12-06')
  await hide.check()
  assert.equal(await date.inputValue(), '2026-12-07')

  // A Sunday event elsewhere in the school year keeps the Sunday column active.
  await page.evaluate(() => localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{
    id: 'sortie', revision: 1, deleted: false, data: { kind: 'meeting', title: 'Portes ouvertes', start: '2027-01-10T09:00:00+01:00' }
  }])))
  await page.reload()
  await grid.getByRole('button', { name: 'dim. 6', exact: true }).waitFor()
  assert.equal(await date.inputValue(), '2026-12-06')
})

test('les volets latéraux sont indépendants et Cette semaine inclut la séance ajoutée cet après-midi', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris' })
  await page.clock.setFixedTime(new Date('2026-12-05T09:00:00+01:00'))
  await page.goto(origin + '/connexion?carnet=local')
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  await page.getByLabel('Masquer les jours de week-end libres toute l’année').check()
  await page.getByRole('button', { name: 'Ajouter', exact: true }).first().click()
  const editor = page.getByRole('dialog')
  await editor.getByLabel('Matière ou intitulé du cours').fill('Géométrie')
  await editor.getByLabel('Début', { exact: true }).fill('2026-12-05T14:00')
  await editor.getByRole('button', { name: 'À préparer' }).click()
  await editor.getByLabel('Tâche à préparer').fill('Sortir les compas')
  await editor.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await editor.waitFor({ state: 'hidden' })
  const panel = page.getByRole('region', { name: 'À préparer' })
  const lesson = page.getByRole('region', { name: 'Prochaine séance' })
  const card = page.getByRole('complementary').filter({ has: panel }).locator('.agenda-brief')
  assert.deepEqual(await card.getByRole('heading', { level: 3 }).allTextContents(), ['Prochaine séance', 'À préparer'])
  const toggle = panel.getByRole('button', { name: 'À préparer' })
  const lessonToggle = lesson.getByRole('button', { name: 'Prochaine séance' })
  assert.equal(await lessonToggle.getAttribute('aria-expanded'), 'false')
  await toggle.press('Enter')
  assert.equal(await panel.getByRole('button', { name: /^lundi$/i }).getAttribute('aria-pressed'), 'true')
  const task = panel.getByRole('checkbox', { name: /Sortir les compas/ })
  assert.equal(await task.count(), 0)
  await panel.getByRole('button', { name: 'Cette semaine' }).click()
  await task.waitFor()
  assert.equal(await task.count(), 1)
  await lessonToggle.press('Space')
  assert.equal(await toggle.getAttribute('aria-expanded'), 'true')
  await toggle.click()
  assert.equal(await lessonToggle.getAttribute('aria-expanded'), 'true')
  await page.reload()
  assert.equal(await toggle.getAttribute('aria-expanded'), 'false')
  assert.equal(await lessonToggle.getAttribute('aria-expanded'), 'true')
  await toggle.click()
  await panel.getByRole('button', { name: 'Cette semaine' }).click()
  await task.click()
  await panel.getByRole('status').filter({ hasText: 'Tout est prêt' }).waitFor()
  const lessonTask = lesson.getByRole('checkbox', { name: 'Sortir les compas' })
  assert.equal(await lessonTask.isChecked(), true)
  await lessonTask.uncheck()
  await task.waitFor()
  assert.equal(await task.isChecked(), false)
})

test('À préparer passe du vendredi au lundi lorsque le week-end est masqué et garde les cases de la fiche après rechargement', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris' })
  await page.clock.setFixedTime(new Date('2026-03-27T20:00:00+01:00'))
  await page.addInitScript(() => {
    if (localStorage.getItem('cafe-latte.local.v1')) {
      return
    }
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([
      ['Photocopier les figures', '5e 1', '2026-03-30T00:15:00+02:00'],
      ['Réserver la salle', '4D', '2026-03-31T14:00:00+02:00'],
      ['Tâche masquée', '5e 1', '2026-03-30T09:00:00+02:00'],
      ['Cours annulé', '4D', '2026-03-31T09:00:00+02:00']
    ].map(([text, group, start], i) => ({
      id: 'preparation-' + i, revision: 1, deleted: false, data: {
        kind: 'lesson', title: 'Mathématiques ' + group, group, start, hidden: i === 2,
        sourceStatus: i === 3 ? 'cancelled' : undefined,
        todos: [{ id: 'tache', text, done: false }]
      }
    }))))
  })
  await page.goto(origin + '/carnet')
  const panel = page.getByRole('region', { name: 'À préparer' })
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  const disclosure = panel.getByRole('button', { name: /À préparer/ })
  assert.equal(await disclosure.getAttribute('aria-expanded'), 'false')
  await disclosure.press('Enter')
  await panel.getByRole('button', { name: 'Demain' }).click()
  await panel.getByText('samedi 28 mars', { exact: true }).waitFor()
  await page.getByLabel('Masquer les jours de week-end libres toute l’année').check()
  await panel.getByRole('button', { name: /^lundi$/i }).waitFor()
  await panel.getByText('lundi 30 mars', { exact: true }).waitFor()
  const copies = panel.getByRole('checkbox', { name: /Photocopier les figures.*5e 1/ })
  const room = panel.getByRole('checkbox', { name: /Réserver la salle.*4D/ })
  assert.equal(await panel.getByRole('checkbox').count(), 1)
  await panel.getByRole('button', { name: 'Cette semaine' }).click()
  await panel.getByRole('status').filter({ hasText: 'Rien à préparer' }).waitFor()
  assert.match(await panel.locator('.period-label').innerText(), /27 mars/)
  await page.getByRole('button', { name: 'Période suivante' }).click()
  assert.deepEqual(await panel.getByRole('heading', { level: 4 }).allTextContents(), ['lundi 30 mars', 'mardi 31 mars'])
  await choose(page, 'Classe', '5e 1')
  assert.equal(await room.count(), 0)
  await choose(page, 'Classe', 'Toutes les classes')
  await copies.focus()
  await copies.press('Space')
  await copies.waitFor({ state: 'detached' })
  assert.equal(await room.evaluate(el => el === document.activeElement), true)
  await room.click()
  await panel.getByRole('status').filter({ hasText: 'Tout est prêt' }).waitFor()
  await panel.getByRole('button', { name: /Afficher les tâches terminées/ }).click()
  assert.equal(await copies.isChecked(), true)
  await room.uncheck()
  await panel.getByRole('button', { name: 'Masquer les tâches terminées (1)' }).waitFor()
  await page.reload()
  await panel.waitFor()
  assert.equal(await disclosure.getAttribute('aria-expanded'), 'true')
  await disclosure.click()
  await page.reload()
  assert.equal(await disclosure.getAttribute('aria-expanded'), 'false')
  await disclosure.click()
  await page.getByLabel('Aller à une date').fill('2026-03-30')
  await room.waitFor()
  assert.equal(await copies.count(), 0)
  const grid = page.getByRole('region', { name: 'Emploi du temps hebdomadaire' })
  await grid.getByRole('button', { name: /Mathématiques 5e 1/ }).click()
  await page.getByRole('dialog').getByRole('button', { name: /^À préparer/ }).click()
  assert.equal(await page.getByRole('dialog').getByRole('checkbox', { name: 'Photocopier les figures' }).isChecked(), true)
})

test('À préparer conserve les modifications concurrentes du carnet lors d’une nouvelle tentative', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris' })
  await page.clock.setFixedTime(new Date('2026-03-29T20:00:00+02:00'))
  const row = { id: 'seance', revision: 1, deleted: false, data: {
    kind: 'lesson', title: 'Mathématiques', group: '4D', start: '2026-03-30T08:00:00+02:00',
    content: 'Fractions', todos: [{ id: 'copies', text: 'Photocopier', done: false }]
  } }
  const writes: string[] = []
  await page.route(new URL('/api/**', origin).href, (route) => {
    const request = route.request(), path = new URL(request.url()).pathname
    if (request.method() !== 'GET') {
      writes.push(path)
    }
    if (path === '/api/items/seance') {
      const body = request.postDataJSON()
      assert.equal(body.baseRevision, row.revision)
      row.revision++
      if (row.revision === 2) {
        row.data.content = 'Fractions et décimaux'
        return route.fulfill({ status: 409, json: { message: 'Cette fiche a été modifiée.' } })
      }
      assert.deepEqual(body.data, { ...row.data, todos: [{ ...row.data.todos[0], done: true }] })
      row.data = body.data
      return route.fulfill({ json: { item: row } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' }, '/api/items': { items: [row] },
      '/api/integrations/teacher': { schools: [] }, '/api/integrations/pronote': { connected: false },
      '/api/integrations/journal/sync': { conflicts: 0 }
    }
    return route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  const panel = page.getByRole('region', { name: 'À préparer' })
  await panel.getByRole('button', { name: /À préparer/ }).click()
  await panel.getByRole('button', { name: 'Demain' }).click()
  const task = panel.getByRole('checkbox', { name: /Photocopier/ })
  await task.waitFor()
  writes.length = 0
  await task.click()
  await panel.getByRole('alert').waitFor()
  assert.equal(await task.isChecked(), false)
  await task.click()
  await panel.getByRole('status').filter({ hasText: 'Tout est prêt' }).waitFor()
  assert.deepEqual(writes, ['/api/items/seance', '/api/items/seance'])
})

test('les préférences du calendrier scolaire restent lisibles sur petit écran sans charger les dates à l’ouverture', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 320, height: 800 } })
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', '[]')
  })
  const requests: string[] = []
  await page.route(url => ['/api/holidays', '/api/public-holidays'].includes(url.pathname), (route) => {
    requests.push(route.request().url())
    return route.fulfill({ json: new URL(route.request().url()).pathname === '/api/holidays' ? { holidays: [] } : {} })
  })
  await page.goto(origin + '/carnet/compte')
  const updated = page.waitForResponse('**/api/public-holidays?territory=saint-pierre-et-miquelon')
  await choose(page, 'Vacances scolaires', 'Saint Pierre et Miquelon')
  await updated
  assert.equal(await chosen(page, 'Jours fériés'), 'Saint Pierre et Miquelon (auto)')
  requests.length = 0
  await page.reload()
  assert.equal(await chosen(page, 'Vacances scolaires'), 'Saint Pierre et Miquelon')
  assert.equal(await chosen(page, 'Jours fériés'), 'Saint Pierre et Miquelon (auto)')
  assert.deepEqual(requests, [])
  assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
})

test('les repères du calendrier et le masquage annuel des week-ends restent indépendants', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1600, height: 1000 }, timezoneId: 'Europe/Paris' })
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([
      ['samedi dans un autre mois', '2027-03-06T11:00:00', '2027-03-07T00:00:00'],
      ['dimanche de l’année précédente', '2026-08-30T09:00:00', '2026-08-30T11:00:00']
    ].map(([title, start, end], i) => ({
      id: 'weekend-' + i, revision: 1, deleted: false, data: { kind: 'meeting', title, start: new Date(start!).toISOString(), end: new Date(end!).toISOString() }
    }))))
  })
  await page.route(url => url.pathname === '/api/holidays' && url.searchParams.get('zone') === 'Zone B', route => route.fulfill({ json: {
    holidays: [{ name: 'Vacances de Noël', start: '2026-12-18T23:00:00Z', end: '2027-01-03T23:00:00Z' }]
  } }))
  await page.route('**/api/public-holidays?territory=metropole', route => route.fulfill({
    json: { '2026-12-25': 'Jour de Noël' }
  }))
  await page.goto(origin + '/carnet')
  const calendar = page.getByRole('heading', { name: 'Calendrier scolaire' })
  const account = page.getByRole('link', { name: /Carnet local/ })
  const agenda = page.getByRole('link', { name: 'Agenda', exact: true })
  await page.getByLabel('Aller à une date').fill('2026-12-25')
  await page.locator('.day-holiday').getByText('Jour férié · Jour de Noël', { exact: true }).waitFor()
  assert.equal(await calendar.count(), 0)
  await account.click()
  await calendar.waitFor()
  assert.equal(await chosen(page, 'Vacances scolaires'), 'Ne pas afficher')
  await choose(page, 'Vacances scolaires', 'Zone B')
  assert.equal(await chosen(page, 'Vacances scolaires'), 'Zone B')
  await agenda.click()
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  await page.getByLabel('Aller à une date').fill('2026-12-25')
  const grid = page.getByRole('region', { name: 'Emploi du temps hebdomadaire' })
  const checkbox = page.getByRole('checkbox', { name: 'Masquer les jours de week-end libres toute l’année' })
  const christmasColumn = grid.locator('.festive').filter({ hasText: 'Jour de Noël' })
  await christmasColumn.getByText('Vacances de Noël', { exact: true }).waitFor()
  assert.equal(await grid.locator('.vacation-label').count(), 7)
  const sheet = page.locator('.day-sheet')
  assert.equal(await sheet.getByRole('checkbox').count(), 0)
  const sheetBounds = (await sheet.boundingBox())!
  assert.ok((await checkbox.boundingBox())!.y >= sheetBounds.y + sheetBounds.height)
  assert.equal(await grid.evaluate(el => getComputedStyle(el).borderBottomRightRadius), '12px')
  assert.equal(await grid.getByRole('button', { name: /^Ajouter le/ }).count(), 7)
  await checkbox.check()
  await grid.getByRole('button', { name: /^Ajouter le dimanche/ }).waitFor({ state: 'detached' })
  assert.equal(await grid.getByRole('button', { name: /^Ajouter le/ }).count(), 6)
  const christmas = page.getByRole('button', { name: /vendredi 25 décembre 2026 — Vacances de Noël — Jour férié · Jour de Noël/ })
  await christmas.waitFor()
  const ordinaryVacation = page.locator('.month-grid').getByRole('button', { name: /jeudi 24 décembre 2026 — Vacances de Noël/ })
  assert.equal(await ordinaryVacation.evaluate(el => getComputedStyle(el, '::before').height), '2px')
  assert.ok(await christmas.evaluate(el => el.classList.contains('festive') && el.classList.contains('vacation')))
  await page.reload()
  await page.getByLabel('Aller à une date').fill('2026-12-25')
  await grid.getByText('Jour de Noël').waitFor()
  assert.equal(await checkbox.isChecked(), true)
  await grid.getByRole('button', { name: 'ven. 25' }).click()
  const strip = page.getByRole('group', { name: 'Choisir un jour' })
  assert.equal(await strip.getByRole('button', { name: /Vacances de Noël/ }).count(), 7)
  await strip.getByRole('button', { name: /vendredi 25 décembre 2026 — Vacances de Noël — Jour férié/ }).waitFor()
  await page.locator('.day-holiday').getByText(/Vacances de Noël.*Jour de Noël/).waitFor()
  await page.getByLabel('Aller à une date').fill('2027-01-04')
  assert.equal(await page.locator('.day-holiday').count(), 0)
  assert.equal(await strip.getByRole('button', { name: /Vacances de Noël/ }).count(), 0)
  await account.click()
  assert.equal(await chosen(page, 'Vacances scolaires'), 'Zone B')
  await choose(page, 'Jours fériés', 'Ne pas afficher')
  await agenda.click()
  await page.getByLabel('Aller à une date').fill('2026-12-25')
  assert.equal((await page.locator('.day-holiday').innerText()).trim(), 'Vacances de Noël')
  await account.click()
  assert.equal(await chosen(page, 'Jours fériés'), 'Ne pas afficher')
  await choose(page, 'Vacances scolaires', 'Ne pas afficher')
  assert.equal(await chosen(page, 'Vacances scolaires'), 'Ne pas afficher')
  await agenda.click()
  await page.getByLabel('Aller à une date').fill('2026-12-25')
  assert.equal(await page.locator('.day-holiday').count(), 0)
  assert.equal(await page.locator('.month-grid .vacation').count(), 0)
})

test('le contenu d’un cours verrouillé se colle à la suite dans un autre événement', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  const source = JSON.parse(await readFile(new URL('./fixtures/event-content.json', import.meta.url), 'utf8'))
  await page.addInitScript((sample) => {
    const start = new Date()
    start.setHours(10, 0, 0, 0)
    const rows = [sample, {
      kind: 'lesson', title: 'Atelier destinataire', group: '5e B', content: 'Déjà présent', contentId: 'existant'
    }, { kind: 'meeting', title: 'Conseil destinataire', content: 'Ordre du jour' }]
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify(rows.map((data, i) => ({
      id: 'copie-' + i, revision: 1, deleted: false,
      data: { ...data, start: start.toISOString(), end: new Date(+start + 3600000).toISOString() }
    }))))
  }, source)
  await page.goto(origin + '/carnet')
  const dialog = page.getByRole('dialog')
  const paste = dialog.getByRole('button', { name: 'Coller le contenu', exact: true })
  const targetButton = page.getByRole('button', { name: /Atelier destinataire/ }).first()
  await targetButton.click()
  assert.equal(await paste.isDisabled(), true)
  await dialog.getByRole('button', { name: 'Fermer', exact: true }).click()
  await page.getByRole('button', { name: /Atelier source/ }).first().click()
  await dialog.getByRole('button', { name: 'Copier le contenu' }).click()
  await dialog.getByText('Contenu copié.', { exact: false }).waitFor()
  assert.equal(await paste.count(), 0)
  await dialog.getByRole('button', { name: 'Fermer', exact: true }).click()
  await page.getByRole('button', { name: /Atelier destinataire/ }).first().click()
  await paste.click()
  await dialog.getByText('Contenu ajouté au brouillon.').waitFor()
  assert.equal(await dialog.getByLabel('Titre du contenu 2').inputValue(), source.lessonTitle)
  assert.equal(await dialog.getByLabel('Texte du contenu 2').locator('strong').innerText(), 'Tracer.')
  await dialog.getByRole('button', { name: /^Travail à faire/ }).click()
  assert.equal(await dialog.getByRole('textbox', { name: 'Devoir 1', exact: true }).inputValue(), 'Exercice 3')
  assert.equal(await dialog.getByText('Feuille PRONOTE', { exact: true }).count(), 0)
  const read = () => page.evaluate(() => JSON.parse(localStorage.getItem('cafe-latte.local.v1')!))
  assert.equal((await read())[1].revision, 1)
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await dialog.waitFor({ state: 'hidden' })
  const [original, target] = await read()
  assert.equal(original.revision, 1)
  assert.equal(target.data.group, '5e B')
  assert.equal(target.data.content, 'Déjà présent')
  assert.equal(target.data.contentId, 'existant')
  assert.deepEqual(target.data.additionalContents[0].attachments, [source.attachments[0]])
  assert.deepEqual(target.data.additionalContents.map((row: { plannedCategory: string }) => row.plannedCategory), ['Cours', 'Travaux pratiques'])
  assert.equal(target.data.additionalContents[1].id, undefined)
  assert.equal(target.data.assignments[0].id, undefined)
  assert.equal(target.data.assignments[0].due, '2026-12-07')
  assert.deepEqual(target.data.todos, [])
  await page.getByRole('button', { name: /Conseil destinataire/ }).first().click()
  await paste.click()
  await dialog.getByText('Contenu ajouté au brouillon.').waitFor()
  assert.match(await dialog.getByLabel('Notes', { exact: true }).inputValue(), /^Ordre du jour\n\nLes triangles[\s\S]+Exercice 3 · lundi 7 décembre$/)
  const options = dialog.getByRole('button', { name: 'Options de collage' })
  assert.equal(await options.getAttribute('aria-expanded'), 'false')
  await options.click()
  const menu = page.getByRole('menu', { name: 'Options de collage' })
  await menu.getByRole('menuitem', { name: 'Coller et remplacer' }).click()
  await dialog.getByText('Contenu remplacé dans le brouillon.').waitFor()
  assert.match(await dialog.getByLabel('Notes', { exact: true }).inputValue(), /^Les triangles[\s\S]+Exercice 3 · lundi 7 décembre$/)
  // The copy stays inside the notebook: a native copy elsewhere neither reads nor clears it.
  await page.evaluate(() => document.dispatchEvent(new Event('copy')))
  assert.equal(await options.isDisabled(), false)
})

test('le menu des séances copie les types et remplace le cahier sans ouvrir la séance', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 } })
  const start = new Date()
  start.setHours(8, 0, 0, 0)
  const shared = { kind: 'lesson', start: start.toISOString(), end: new Date(+start + 3600000).toISOString() }
  const todos = [{ id: 'todo', text: 'Feutres', done: false }]
  const records = [{
    ...shared, title: 'Cours source', lessonTitle: 'Angles', content: 'Construire.', contentId: 'original',
    lessonCategories: [{ key: lessonCategoryKey('original'), title: 'Angles', name: 'Cours' }],
    categoryDrafts: { [lessonCategoryKey('original')]: 'Devoir sur table' },
    additionalContents: [{ title: 'Manipuler', ops: [{ insert: 'Tracer.\n' }], attachments: [], plannedCategory: 'Travaux pratiques' }],
    assignments: [{ text: 'Exercice 2' }]
  }, {
    ...shared, title: 'Cours cible', group: '4D', lessonTitle: 'Avant', content: 'À remplacer', contentId: 'destination',
    lessonCategories: [{ key: lessonCategoryKey('destination'), title: 'Avant', name: 'Cours' }],
    assignments: [{ text: 'Ancien devoir' }], todos
  }, { ...shared, title: 'Cours verrouillé', journalAccess: 'locked', content: 'Lecture seule' }]
  await page.addInitScript((data) => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify(data.map((row, i) => ({ id: 'menu-' + i, revision: 1, deleted: false, data: row }))))
  }, records)
  await page.goto(origin + '/carnet')
  const dialog = page.getByRole('dialog')
  const menu = page.getByRole('menubar', { name: 'Actions de la séance' })
  const replace = menu.getByRole('menuitem', { name: 'Coller et remplacer' })
  const source = page.locator('[data-lesson-id="menu-0"]')
  const target = page.locator('[data-lesson-id="menu-1"]')
  // Day entries share the timeline surface and still behave as native keyboard controls.
  assert.equal(await source.evaluate(row => getComputedStyle(row).backgroundColor), 'rgba(0, 0, 0, 0)')
  await source.press('Enter')
  await dialog.waitFor()
  await page.keyboard.press('Escape')
  await dialog.waitFor({ state: 'hidden' })
  await page.getByRole('button', { name: 'Saisie du cahier' }).click()
  await source.click({ button: 'right' })
  assert.equal(await replace.isDisabled(), true)
  assert.equal(await menu.getByRole('menuitem', { name: /envoyer/ }).count(), 0)
  await menu.getByRole('menuitem', { name: 'Copier', exact: true }).click()
  await page.getByText('Contenu de « Angles » copié.').waitFor()
  assert.equal(await dialog.count(), 0)
  await page.locator('[data-lesson-id="menu-2"]').click({ button: 'right' })
  assert.equal(await replace.isDisabled(), true)
  await menu.press('Escape')
  await target.focus()
  await target.press('Shift+F10')
  await replace.click()
  // The saved lesson changes at once, and the toast offers to undo it.
  await page.getByText('Contenu remplacé dans « Cours cible · 4D ».').waitFor()
  assert.equal(await dialog.count(), 0)
  const read = () => page.evaluate(() => JSON.parse(localStorage.getItem('cafe-latte.local.v1')!)[1])
  const { data: saved, revision } = await read()
  assert.equal(revision, 2)
  assert.equal(saved.lessonTitle, 'Angles')
  assert.deepEqual(saved.assignments.map((row: { text: string }) => row.text), ['Exercice 2'])
  assert.equal(saved.contentId, 'destination')
  assert.equal(saved.title, 'Cours cible')
  assert.equal(saved.group, '4D')
  assert.deepEqual(saved.todos, todos)
  assert.deepEqual(saved.categoryDrafts, { [lessonCategoryKey('destination')]: 'Devoir sur table' })
  assert.equal(saved.additionalContents[0].plannedCategory, 'Travaux pratiques')
  await page.getByRole('button', { name: 'Annuler', exact: true }).click()
  await page.getByText('Collage annulé.').waitFor()
  assert.equal((await read()).data.lessonTitle, 'Avant')
})

test('le cours actif précède son annulation et les séances absentes restent consultables', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, timezoneId: 'Europe/Paris' })
  await page.clock.setFixedTime(new Date('2026-10-13T08:00:00+02:00'))
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    const data = { kind: 'lesson', start: '2026-10-13T08:20:00+02:00', end: '2026-10-13T09:13:00+02:00' }
    const rows = [
      { ...data, title: 'Annulé', sourceStatus: 'cancelled' },
      { ...data, title: 'Remplacement', sourceStatus: 'active' },
      { ...data, title: 'Sortie', sourceStatus: 'absent', hiddenByAbsence: true }
    ]
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify(rows.map((item, index) => ({ id: 'item-' + index, revision: 1, deleted: false, data: item }))))
  })
  await page.goto(origin + '/carnet')
  for (const range of ['Jour', 'Semaine']) {
    await page.getByRole('button', { name: range, exact: true }).click()
    const rows = page.locator('[data-lesson-id]')
    await rows.first().waitFor()
    assert.deepEqual(await rows.evaluateAll(nodes => nodes.map(node => node.dataset.lessonId)), ['item-1', 'item-0'])
    const eye = page.getByRole('button', { name: 'Afficher les cours masqués' })
    await eye.click()
    await page.locator('[data-lesson-id="item-2"]').waitFor()
    await eye.click()
  }
})

test('la saisie du cahier enregistre en changeant de séance et le menu agit sur la page ouverte', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 } })
  const start = new Date()
  start.setHours(8, 0, 0, 0)
  const lesson = (title: string, hour: number, content = '') => ({
    kind: 'lesson', title, content, start: new Date(new Date(start).setHours(hour)).toISOString(),
    end: new Date(new Date(start).setHours(hour + 1)).toISOString()
  })
  await page.addInitScript((rows) => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify(rows.map((data, i) => ({ id: 'saisie-' + i, revision: 1, deleted: false, data }))))
  }, [lesson('Français', 8, 'Dictée'), lesson('Histoire', 10), lesson('Sciences', 14)])
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: 'Saisie du cahier' }).click()
  await page.getByRole('heading', { name: 'Choisissez une séance' }).waitFor()
  const page1 = page.locator('[data-lesson-id="saisie-1"]'), page2 = page.locator('[data-lesson-id="saisie-2"]')
  await page1.click()
  const editor = page.getByRole('region', { name: 'Histoire' })
  await editor.getByLabel('Titre de la séance').fill('Les Gaulois')
  const weeks = page.getByRole('group', { name: /Semaines de l’année scolaire/ })
  const selected = weeks.locator('button[aria-pressed=true]')
  const initial = await selected.getAttribute('aria-label')
  assert.ok(initial)
  const other = weeks.getByRole('button', { name: initial.startsWith('Semaine 1 —') ? /^Semaine 2 —/ : /^Semaine 1 —/ })
  await other.click()
  await page1.waitFor({ state: 'detached' })
  assert.equal(await editor.getByLabel('Titre de la séance').inputValue(), 'Les Gaulois')
  await weeks.getByRole('button', { name: initial, exact: true }).click()
  await page1.waitFor()
  assert.equal(await page.getByRole('checkbox', { name: /Envoyer vers PRONOTE à chaque/ }).count(), 0)
  assert.equal(await page1.getAttribute('aria-current'), 'true')
  // Opening the next lesson saves the page being written, without any dialog.
  await page2.click()
  await page.getByRole('region', { name: 'Sciences' }).waitFor()
  assert.equal(await page.getByRole('dialog').count(), 0)
  const read = () => page.evaluate(() => JSON.parse(localStorage.getItem('cafe-latte.local.v1')!))
  assert.equal((await read())[1].data.lessonTitle, 'Les Gaulois')
  // The context menu copies a saved lesson and pastes into the open page as a draft.
  const sciences = page.getByRole('region', { name: 'Sciences' })
  await sciences.getByRole('button', { name: 'Cahier de textes' }).click()
  await page.locator('[data-lesson-id="saisie-0"]').click({ button: 'right' })
  await page.getByRole('menuitem', { name: 'Copier', exact: true }).click()
  await page.getByText('Contenu de « Français » copié.').waitFor()
  await page2.click({ button: 'right' })
  await page.getByRole('menuitem', { name: 'Coller', exact: true }).click()
  await sciences.getByText('Contenu ajouté au brouillon.').waitFor()
  assert.equal((await read())[2].revision, 1)
  await sciences.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await page.waitForFunction(() => JSON.parse(localStorage.getItem('cafe-latte.local.v1')!)[2].revision === 2)
  assert.equal((await read())[2].data.content, 'Dictée')
  // Below the tablet width, the mode is not offered, but a narrowed window can still leave it.
  await page.setViewportSize({ width: 900, height: 900 })
  await page.getByRole('button', { name: 'Terminer la saisie' }).click()
  await page.getByRole('button', { name: 'Semaine', exact: true }).waitFor()
  assert.equal(await page.getByRole('button', { name: 'Saisie du cahier' }).isVisible(), false)
})

test('coller et envoyer relit la cible, ajoute ou remplace puis envoie une seule fois après la sauvegarde', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, timezoneId: 'Europe/Paris' })
  await page.clock.setFixedTime(new Date('2026-12-14T18:00:00+01:00'))
  const items = ['Source', 'Destination', 'Verrouillée'].map((title, i) => ({
    id: 'paste-' + i, revision: 1, deleted: false, data: {
      kind: 'lesson', title, schoolId: 'college', fromFeed: true,
      journalAccess: i === 2 ? 'locked' : 'editable',
      start: '2026-12-14T1' + i + ':00:00+01:00', end: '2026-12-14T1' + i + ':50:00+01:00',
      content: i ? 'Avant' : 'Construire.', homework: i ? 'Lire.' : 'Tracer.'
    }
  }))
  const target = items[1]!
  const calls: string[] = []
  let reject = false
  await page.route(new URL('/api/**', origin).href, (route) => {
    const request = route.request(), path = new URL(request.url()).pathname
    const reply = (json: unknown) => route.fulfill({ json })
    if (path === '/api/items/paste-1') {
      calls.push('save')
      if (reject) {
        return route.fulfill({ status: 400, json: { data: { message: 'Enregistrement refusé.' } } })
      }
      target.data = request.postDataJSON().data
      target.revision++
      return reply({ item: target })
    }
    if (path === '/api/integrations/teacher' && request.method() === 'POST') {
      const { action, itemId, preferCalendar, field } = request.postDataJSON()
      if (action === 'warm') {
        return reply({})
      }
      assert.equal(itemId, target.id)
      if (preferCalendar) {
        if (target.revision === 1) {
          target.data.content = 'Consigne relue.'
          target.revision++
        }
        return reply({ fields: {}, item: target })
      }
      if (action === 'write') {
        calls.push(field)
      }
      return reply({
        provider: 'device', key: 'version', automaticPublication: true, published: action === 'write', remote: {},
        fields: { content: { state: field ? 'equal' : 'write' }, homework: { state: field === 'homework' ? 'equal' : 'write' } }
      })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' }, '/api/items': { items },
      '/api/integrations/teacher': { schools: [] }, '/api/integrations/pronote': { connected: false }
    }
    return reply(responses[path] ?? {})
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: 'Saisie du cahier' }).click()
  const contextMenu = async (id: number) => {
    await page.locator('[data-lesson-id="paste-' + id + '"]').click({ button: 'right' })
    const menu = page.getByRole('menubar', { name: 'Actions de la séance' })
    await menu.waitFor()
    return menu
  }
  const send = { name: 'Coller et envoyer', exact: true }
  const empty = await contextMenu(1)
  assert.ok(await empty.getByRole('menuitem', send).isDisabled())
  await empty.press('Escape')
  await (await contextMenu(0)).getByRole('menuitem', { name: 'Copier' }).click()
  await page.getByText('Contenu de « Source » copié.').waitFor()
  const locked = await contextMenu(2)
  assert.equal(await locked.getByRole('menuitem', send).count(), 0)
  await locked.press('Escape')
  await (await contextMenu(1)).getByRole('menuitem', send).click()
  await page.getByText('Séance envoyée vers PRONOTE.').waitFor()
  assert.deepEqual(calls, ['save', 'content', 'homework'])
  assert.equal(target.data.content, 'Consigne relue.')
  assert.equal(target.data.homework, 'Lire.\n\nTracer.')
  await page.getByRole('button', { name: 'Terminer la saisie' }).click()
  await page.locator('[data-lesson-id="paste-1"]').click()
  const replace = async () => {
    const options = page.getByRole('button', { name: 'Options de collage' })
    await options.evaluate(button => button.scrollIntoView({ block: 'center', behavior: 'instant' }))
    await options.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))
    await options.click()
    await page.getByRole('menuitem', { name: 'Coller, remplacer et envoyer' }).click()
  }
  reject = true
  await replace()
  await page.getByRole('dialog').getByText('Enregistrement refusé.').first().waitFor()
  assert.deepEqual(calls, ['save', 'content', 'homework', 'save'])
  reject = false
  await replace()
  await page.getByRole('dialog', { name: 'Envoyer vers PRONOTE' }).getByText('Séance envoyée vers PRONOTE.').waitFor()
  assert.deepEqual(calls, ['save', 'content', 'homework', 'save', 'save', 'content', 'homework'])
  assert.equal(target.data.content, 'Construire.')
  assert.equal(target.data.homework, 'Tracer.')
})

test('en saisie du cahier, la corbeille reste près de l’enregistrement avec ou sans envoi automatique', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, timezoneId: 'Europe/Paris' })
  await page.clock.setFixedTime(new Date('2026-12-14T15:40:00+01:00'))
  const item = { id: 's3', revision: 1, deleted: false, data: {
    kind: 'lesson', title: 'Mathématiques', schoolId: 'college', fromFeed: true,
    journalAccess: 'editable', start: '2026-12-14T15:37:00+01:00', end: '2026-12-14T16:30:00+01:00',
    content: 'Aire en cm'
  } }
  await page.route(new URL('/api/**', origin).href, (route) => {
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' }, '/api/items': { items: [item] },
      '/api/integrations/teacher': { schools: [], fields: {}, item }, '/api/integrations/pronote': { connected: false }
    }
    return route.fulfill({ json: responses[new URL(route.request().url()).pathname] ?? {} })
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: 'Saisie du cahier' }).click()
  await page.locator('[data-lesson-id="s3"]').click()
  const rail = page.getByRole('group', { name: /Semaines de l’année scolaire 2026–2027/ })
  const week = rail.getByRole('button', { name: /^Semaine 16 —/ })
  assert.equal(await week.getAttribute('aria-pressed'), 'true')
  await week.focus()
  await week.press('ArrowRight')
  await page.keyboard.press('Enter')
  assert.equal(await rail.getByRole('button', { name: /^Semaine 17 —/ }).getAttribute('aria-pressed'), 'true')
  await week.click()
  const editor = page.locator('.inline-entry')
  const content = editor.getByRole('textbox', { name: 'Contenu de la séance' })
  await content.click()
  await page.keyboard.press('End')
  await editor.getByRole('button', { name: 'Exposant', exact: true }).click()
  await page.keyboard.type('2')
  assert.equal(await content.locator('sup').innerText(), '2')
  await editor.getByRole('button', { name: 'Visibilité' }).click()
  const visibility = editor.getByRole('combobox', { name: 'Dans PRONOTE' })
  assert.match(await visibility.innerText(), /Par défaut dans PRONOTE/)
  await choose(editor, 'Dans PRONOTE', 'À partir du…')
  assert.equal(await editor.getByLabel('Visible à partir du').inputValue(), '2026-12-14')
  await choose(editor, 'Dans PRONOTE', 'Dès l’envoi')
  assert.equal(await editor.getByLabel('Visible à partir du').count(), 0)
  await choose(editor, 'Dans PRONOTE', 'Par défaut dans PRONOTE')
  const automatic = page.getByRole('checkbox', { name: /Envoyer vers PRONOTE à chaque/ })
  const weekend = page.getByRole('checkbox', { name: /Masquer les jours de week-end/ })
  async function checkPlacement() {
    for (const [card, option] of [[editor, automatic], [page.locator('.day-sheet'), weekend]] as const) {
      const bounds = (await card.boundingBox())!
      const label = (await page.locator('label').filter({ has: option }).boundingBox())!
      assert.ok(Math.abs(label.x - bounds.x) < 1)
      const gap = label.y - bounds.y - bounds.height
      assert.ok(gap > 0 && gap <= 16)
    }
  }
  await checkPlacement()
  for (const enabled of [false, true]) {
    await automatic.setChecked(enabled)
    assert.equal(await page.evaluate(() => localStorage.getItem('cafe-latte.agenda.send-on-save') === 'true'), enabled)
    const remove = (await editor.getByRole('button', { name: 'Supprimer', exact: true }).boundingBox())!
    const save = (await editor.getByRole('button', { name: enabled ? 'Enregistrer et envoyer' : 'Enregistrer', exact: true }).boundingBox())!
    assert.ok(Math.abs(remove.y + remove.height / 2 - save.y - save.height / 2) < 1)
    assert.ok(save.x >= remove.x + remove.width && save.x - remove.x - remove.width <= 16)
    await page.setViewportSize({ width: 320, height: 800 })
    await checkPlacement()
    assert.ok(await editor.evaluate(el => el.scrollWidth <= el.clientWidth))
    await page.setViewportSize({ width: 1440, height: 900 })
  }
})

test('un fichier du brouillon copié reste disponible après l’abandon de sa fiche source', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const start = new Date().toISOString()
  const entries = ['Source', 'Destination'].map((title, index) => ({
    id: String(index), revision: 1, deleted: false, data: { kind: 'lesson', title, start, end: new Date(Date.parse(start) + 3600000).toISOString() }
  }))
  const bytes = Buffer.from('Construction au compas')
  const id = createHash('sha256').update(bytes).digest('hex')
  const uploads: Buffer[] = []
  let saved: { attachments: unknown[] } | undefined
  await page.route(new URL('/api/**', origin).href, (route) => {
    const path = new URL(route.request().url()).pathname
    if (path === '/api/files' && route.request().method() === 'POST') {
      uploads.push(route.request().postDataBuffer()!)
      return route.fulfill({ json: { id } })
    }
    if (path === '/api/items/1' && route.request().method() === 'PUT') {
      saved = route.request().postDataJSON().data
      return route.fulfill({ json: { item: { ...entries[1], revision: 2, data: saved } } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' },
      '/api/items': { items: entries },
      '/api/integrations/teacher': { schools: [] },
      '/api/integrations/pronote': { connected: false },
      '/api/integrations/journal/sync': { conflicts: 0 }
    }
    return route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet')
  const dialog = page.getByRole('dialog')
  await page.getByRole('button', { name: /Source/ }).first().click()
  await dialog.locator('input[type=file]').first().setInputFiles({ name: 'compas.txt', mimeType: 'text/plain', buffer: bytes })
  await dialog.getByText('compas.txt', { exact: true }).waitFor()
  await dialog.getByRole('button', { name: 'Copier le contenu' }).click()
  await dialog.getByText('Contenu copié.', { exact: false }).waitFor()
  await dialog.getByRole('button', { name: 'Abandonner le brouillon' }).click()
  await page.getByRole('button', { name: 'Abandonner', exact: true }).click()
  await page.getByRole('button', { name: /Destination/ }).first().click()
  await dialog.getByRole('button', { name: 'Coller le contenu' }).click()
  await dialog.getByText('compas.txt', { exact: true }).waitFor()
  assert.deepEqual(uploads, [])
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await dialog.waitFor({ state: 'hidden' })
  assert.deepEqual(uploads, [bytes])
  assert.ok(saved)
  assert.deepEqual(saved.attachments, [{ label: 'compas.txt', fileId: id }])
})

test('une copie vide désactive Coller même si le navigateur ne donne pas accès au presse-papiers', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.addInitScript(() => {
    const now = new Date()
    now.setHours(9, 0, 0, 0)
    const data = {
      kind: 'meeting', title: 'Conseil du jour', content: 'Préparer le bilan',
      start: now.toISOString(), end: new Date(+now + 3600000).toISOString()
    }
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{ id: 'conseil', revision: 1, deleted: false, data }]))
    Object.defineProperty(navigator, 'clipboard', { value: undefined })
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: /Conseil du jour/ }).first().click()
  const dialog = page.getByRole('dialog')
  const paste = dialog.getByRole('button', { name: 'Coller le contenu' })
  const copy = dialog.getByRole('button', { name: 'Copier le contenu' })
  assert.equal(await paste.isDisabled(), true)
  await copy.click()
  await dialog.getByText('Contenu copié.', { exact: false }).waitFor()
  assert.equal(await paste.isEnabled(), true)
  const notes = dialog.getByLabel('Notes', { exact: true })
  await notes.fill('  ')
  await copy.click()
  await dialog.getByText('Aucun contenu à copier.').waitFor()
  assert.equal(await paste.isDisabled(), true)
  await notes.fill('Deuxième point')
  await copy.click()
  await dialog.getByText('Contenu copié.', { exact: false }).waitFor()
  await notes.focus()
  await page.keyboard.press('Control+a')
  await page.keyboard.press('Control+c')
  // The copy belongs to the notebook: copying text natively leaves it available.
  assert.equal(await paste.isEnabled(), true)
})

test('Prochaine séance propose de renouveler uniquement la liaison refusée par PRONOTE', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris', viewport: { width: 390, height: 844 } })
  await page.clock.setFixedTime(new Date('2026-12-03T08:30:00+01:00'))
  const portal = 'https://college.example.invalid/pronote/professeur.html'
  const other = 'https://lycee.example.invalid/pronote/professeur.html'
  const message = 'PRONOTE a refusé la connexion enregistrée.'
  let reads = 0
  await page.route(new URL('/api/**', origin).href, (route) => {
    const request = route.request(), path = new URL(request.url()).pathname
    if (path.endsWith('/teacher') && request.method() === 'POST' && request.postDataJSON().action === 'read') {
      reads++
      return route.fulfill({ status: 409, json: { data: { code: 'teacher_login_required', portal, message } } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' },
      '/api/items': { items: [{ id: 'lesson', revision: 1, deleted: false, data: {
        kind: 'lesson', title: 'Mathématiques', schoolId: 'college', schoolPortal: portal, start: '2026-12-03T09:00:00+01:00'
      } }] },
      '/api/integrations/teacher': { portal: other, schools: [
        { portal: other, label: 'Lycée' }, { portal, label: 'Collège', renewalRequired: true }
      ] },
      '/api/integrations/pronote': { connected: true, lastRefresh: Date.now() },
      '/api/integrations/journal/sync': { conflicts: 0 }
    }
    return route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet')
  const card = page.getByRole('region', { name: 'Prochaine séance' })
  await card.getByRole('button', { name: 'Prochaine séance' }).click()
  await card.getByText(message).waitFor()
  assert.equal(await card.getByRole('button', { name: 'Relire le cahier' }).count(), 0)
  await card.getByRole('link', { name: 'Renouveler la connexion' }).click()
  await page.getByRole('button', { name: 'QR code', exact: true }).waitFor()
  assert.equal(new URL(page.url()).searchParams.get('etablissement'), portal)
  await page.goto(origin + '/carnet/pronote')
  await page.getByRole('status').filter({ hasText: message }).waitFor()
  await page.getByRole('button', { name: 'QR code', exact: true }).waitFor()
  assert.match(await chosen(page, 'Établissement'), /college\.example\.invalid/)
  await choose(page, 'Établissement', new URL(other).host)
  await page.getByText('Compte professeur lié', { exact: true }).waitFor()
  assert.equal(await page.getByText(message).count(), 0)
  assert.equal(reads, 1)
})

test('Prochaine séance lit le cahier PRONOTE avant la première ouverture et suit le filtre de classe', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris' })
  await page.clock.install({ time: new Date('2026-12-03T08:30:00+01:00') })
  const lessons = [
    { id: 'premier', hour: '09', group: '6e A' }, { id: 'suivant', hour: '11', group: '4e B' }
  ].map(({ id, hour, group }) => ({
    id, revision: 1, deleted: false,
    data: { kind: 'lesson', title: 'Mathématiques', schoolId: 'college', group, start: '2026-12-03T' + hour + ':00:00+01:00' }
  }))
  const reads: string[] = []
  let finishRetry!: () => void
  const retry = new Promise<void>(resolve => (finishRetry = resolve))
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const req = route.request(), path = new URL(req.url()).pathname
    let body: unknown = {}
    if (path.endsWith('/auth/me')) {
      body = { email: 'demo@example.invalid' }
    }
    if (path.endsWith('/items')) {
      // The first page contains a later lesson. Only the complete timetable identifies the next one.
      const after = new URL(req.url()).searchParams.get('after')
      body = after === '0' ? { items: [lessons[1]], more: true, cursor: 1 } : { items: after === '1' ? [lessons[0]] : [], cursor: 2 }
    }
    if (path.endsWith('/instance')) {
      body = { offer: { mode: 'free' } }
    }
    if (path.endsWith('/integrations/teacher')) {
      body = { schools: [] }
      if (req.method() === 'POST' && req.postDataJSON().action === 'read') {
        const { itemId } = req.postDataJSON()
        const lesson = lessons.find(row => row.id === itemId)!
        const firstAttempt = !reads.includes(itemId)
        reads.push(itemId)
        if (itemId === 'suivant' && firstAttempt) {
          return route.fulfill({ status: 503, json: { data: { message: 'PRONOTE momentanément indisponible.' } } })
        }
        if (itemId === 'suivant') {
          await retry
        }
        body = { fields: {}, item: { ...lesson, revision: 2, data: { ...lesson.data,
          lessonTitle: itemId === 'premier' ? 'Les fractions' : 'Les triangles',
          content: 'Construire une figure.', assignments: [{ text: 'Terminer la construction.' }],
          attachments: [{ label: 'La figure', url: 'https://example.invalid/figure' }]
        } } }
      }
    }
    await route.fulfill({ json: body })
  })
  await page.goto(origin + '/carnet')
  const card = page.getByRole('region', { name: 'Prochaine séance' })
  await card.getByText('Les fractions', { exact: true }).first().waitFor()
  await card.getByRole('button', { name: 'Prochaine séance' }).click()
  await card.getByText('Construire une figure.').waitFor()
  await card.getByText('Documents et liens').click()
  await card.getByRole('link', { name: 'La figure' }).waitFor()
  await card.getByText('Travail donné').click()
  await card.getByText('Terminer la construction.').waitFor()
  assert.equal(await page.getByRole('dialog').count(), 0)
  await page.getByRole('link', { name: 'Écran de classe', exact: true }).click()
  await page.getByRole('button', { name: 'Ajouter un module Prochaine séance' }).click()
  await page.locator('.board-shell').getByText('Les fractions', { exact: true }).waitFor()
  await page.clock.fastForward(10_000)
  assert.deepEqual(reads, ['premier'])
  await page.getByRole('link', { name: 'Agenda', exact: true }).click()
  await page.getByRole('button', { name: 'Abandonner', exact: true }).click()
  await choose(page, 'Classe', '4e B')
  await card.getByText('PRONOTE momentanément indisponible.').waitFor()
  await card.getByRole('button', { name: 'Relire le cahier' }).click()
  await card.getByRole('button', { name: 'Lecture en cours…', disabled: true }).waitFor()
  assert.equal(await card.getByText('PRONOTE momentanément indisponible.').isVisible(), true)
  finishRetry()
  await card.getByText('Les triangles', { exact: true }).first().waitFor()
  await card.getByText('PRONOTE momentanément indisponible.').waitFor({ state: 'hidden' })
  assert.deepEqual(reads, ['premier', 'suivant', 'suivant'])
})

test('Prochaine séance suit la vue, montre le travail attendu et ouvre le nouveau devoir au clavier', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris' })
  await page.clock.install({ time: new Date('2026-12-03T14:59:30+01:00') })
  await page.addInitScript(() => {
    if (localStorage.getItem('cafe-latte.local.v1')) {
      return
    }
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([
      { title: 'Triangles', start: '2026-12-03T14:00:00+01:00', end: '2026-12-03T15:00:00+01:00',
        sourceDescription: '<strong>Donné le 01/12 :</strong><div>Apporter le compas.</div>',
        todos: [{ id: 'fiches', text: 'Sortir les fiches', done: false }],
        lessonTitle: 'Construction au compas', content: 'Construire deux triangles.',
        contentOps: [{ insert: 'Construire', attributes: { bold: true } }, { insert: ' deux ' }, { insert: 'triangles', attributes: { underline: true } }, { insert: '.\n' }],
        attachments: [{ label: 'Construction', url: 'https://example.org/figure' }] },
      { title: 'Proportionnalité', start: '2026-12-04T08:00:00+01:00' }
    ].map((data, i) => ({ id: 'test-' + i, deleted: false, revision: 1, data: { kind: 'lesson', group: '5e 1', ...data } }))))
  })
  await page.goto(origin + '/carnet')
  const card = page.getByRole('region', { name: 'Prochaine séance' })
  const toggle = card.getByRole('button', { name: 'Prochaine séance' })
  const givenWork = card.locator('details').filter({ has: page.locator(':scope > summary', { hasText: 'Travail donné' }) })
  await card.getByText('En cours', { exact: true }).waitFor()
  const description = await toggle.evaluate(button => button.getAttribute('aria-describedby')?.split(' ')
    .map(id => document.getElementById(id)?.textContent).join(' '))
  assert.match(description ?? '', /Triangles/)
  await card.getByText('5e 1', { exact: true }).waitFor()
  await card.getByText('14:00 – 15:00', { exact: true }).waitFor()
  assert.equal(await card.getByText('Apporter le compas.').isVisible(), false)
  const edit = card.getByRole('button', { name: 'Modifier la séance' })
  assert.equal(await edit.count(), 0)
  await toggle.press('Enter')
  await edit.press('Enter')
  const editor = page.getByRole('dialog')
  assert.equal(await editor.getByLabel('Matière ou intitulé du cours').inputValue(), 'Triangles')
  await editor.getByRole('button', { name: 'Fermer', exact: true }).click()
  await card.getByText('Apporter le compas.').waitFor()
  assert.equal(await card.locator('.lesson-block strong').innerText(), 'Construction au compas')
  await card.getByRole('checkbox', { name: 'Sortir les fiches' }).check()
  await card.getByText('Documents et liens').click()
  assert.equal(await card.getByRole('link', { name: 'Construction' }).getAttribute('href'), 'https://example.org/figure')
  assert.equal(await card.getByRole('button', { name: 'Envoyer vers PRONOTE' }).count(), 0)
  assert.equal(await card.getByRole('button', { name: 'Ajouter du travail' }).count(), 0)
  await givenWork.locator('summary').press('Space')
  await givenWork.getByRole('button', { name: 'Ajouter du travail' }).click()
  const dialog = page.getByRole('dialog'), input = dialog.getByRole('textbox', { name: 'Devoir 1', exact: true })
  await input.waitFor()
  await page.waitForFunction(() => document.activeElement?.tagName === 'TEXTAREA')
  await input.fill('Exercices 3 et 4')
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await givenWork.getByText('Exercices 3 et 4').waitFor()
  await toggle.press('Space')
  assert.equal(await edit.count(), 0)
  assert.equal(await givenWork.getByText('Exercices 3 et 4').isVisible(), false)
  await toggle.press('Enter')
  await givenWork.getByText('Exercices 3 et 4').waitFor()
  await page.getByRole('link', { name: 'Écran de classe', exact: true }).click()
  await page.getByRole('button', { name: 'Ajouter un module Prochaine séance' }).click()
  for (const scope of [page.locator('.board-shell'), page.locator('.projection')]) {
    if (!await scope.count()) {
      await page.getByRole('button', { name: 'Projeter', exact: true }).click()
    }
    const lesson = scope.locator('.module-lesson')
    assert.equal(await lesson.locator('.content strong').innerText(), 'Construire')
    assert.equal(await lesson.locator('.content u').innerText(), 'triangles')
    assert.equal(await lesson.getByText('Sortir les fiches').count(), 0)
    const expected = lesson.locator('summary', { hasText: 'Travail pour cette séance' })
    const given = lesson.locator('summary', { hasText: 'Travail à faire' })
    assert.equal(await lesson.locator('details[open]').count(), 0)
    await expected.press('Enter')
    await lesson.getByText('Apporter le compas.').waitFor()
    assert.equal(await lesson.getByText('Exercices 3 et 4').isVisible(), false)
    await given.press('Space')
    await lesson.getByText('Exercices 3 et 4').waitFor()
    assert.equal(await lesson.locator('details[open]').count(), 2)
    await expected.click()
    await given.click()
    await scope.getByRole('button', { name: 'Ouvrir', exact: true }).click()
    assert.equal(await dialog.getByLabel('Matière ou intitulé du cours').inputValue(), 'Triangles')
    await dialog.getByRole('button', { name: 'Fermer', exact: true }).click()
  }
  await page.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await page.getByText('Écran enregistré.').waitFor()
  await page.getByRole('link', { name: 'Agenda', exact: true }).click()
  await page.clock.fastForward(60_000)
  await card.waitFor({ state: 'detached' })
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  await card.getByText('Proportionnalité', { exact: true }).waitFor()
  await page.getByRole('button', { name: 'Période suivante' }).click()
  await card.waitFor({ state: 'detached' })
})

test('la fenêtre de publication compare les versions puis actualise le cahier dès la confirmation', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 }, timezoneId: 'Europe/Paris' })
  await page.clock.setFixedTime(new Date('2026-12-08T14:10:00+01:00'))
  const item = { id: 'seance', revision: 1, deleted: false, data: {
    kind: 'lesson', title: 'Mathématiques - 5e 1', group: '5e 1', schoolId: 'college', fromFeed: true,
    journalAccess: 'editable', start: '2026-12-08T14:06:00+01:00', end: '2026-12-08T14:59:00+01:00',
    content: 'Construire deux triangles de même aire.', homework: ''
  } }
  const remote = 'Construire un triangle de 12 cm².'
  let state = 'conflict'
  const calls: string[] = []
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const req = route.request(), path = new URL(req.url()).pathname
    const response = (json: unknown) => route.fulfill({ json })
    if (path === '/api/items/seance') {
      item.revision++
      item.data = req.postDataJSON().data
      return response({ item })
    }
    if (path === '/api/integrations/teacher' && req.method() === 'POST') {
      const { action, preferCalendar } = req.postDataJSON()
      if (action === 'warm') {
        return response({})
      }
      if (!preferCalendar) {
        calls.push(action)
      }
      if (action === 'write') {
        state = 'equal'
      }
      return response({ provider: 'device', key: 'lecture', published: action === 'write', fields: {
        content: { state, value: item.data.content }, homework: { state: 'equal' }
      }, local: { content: item.data.content }, remote: { content: remote }, item })
    }
    if (path.startsWith('/api/integrations/journal/')) {
      const action = path.split('/').at(-1)!
      calls.push(action)
      if (action === 'resolve') {
        assert.deepEqual(req.postDataJSON(), { itemId: 'seance', revision: item.revision, remoteVersion: 'version-lue', choice: 'local' })
        state = 'write'
      }
      if (action === 'seance') {
        return response({ itemId: 'seance', revision: item.revision, remoteVersion: 'version-lue',
          sections: [{ field: 'content', conflict: true, differences: [{ label: 'Texte', local: item.data.content, remote }] }]
        })
      }
      return response(action === 'conflicts' ? { conflicts: [{ itemId: 'seance' }] } : { conflicts: Number(state === 'conflict') })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' }, '/api/items': { items: [item] },
      '/api/integrations/teacher': { schools: [] }, '/api/integrations/pronote': { connected: false }
    }
    return response(responses[path] ?? {})
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: /Mathématiques/ }).first().click()
  const timetable = page.getByRole('dialog').locator('.timetable-source')
  assert.equal(await timetable.locator('strong').innerText(), 'Mathématiques')
  assert.equal(await timetable.getByText('5e 1', { exact: true }).count(), 1)
  await page.getByRole('dialog').getByRole('button', { name: 'Enregistrer et envoyer vers PRONOTE', exact: true }).click()
  assert.equal(item.data.title, 'Mathématiques - 5e 1')
  const modal = page.getByRole('dialog', { name: 'Envoyer vers PRONOTE' })
  await modal.getByRole('table').waitFor()
  assert.match(await modal.innerText(), /Mathématiques\s+5e 1/)
  assert.equal(await modal.getByRole('columnheader', { name: 'PRONOTE' }).count(), 1)
  assert.ok(await modal.locator('mark').count() > 0)
  assert.ok(!calls.includes('write'))
  await page.setViewportSize({ width: 390, height: 844 })
  assert.equal(await modal.locator('.mobile-source').first().isVisible(), true)
  assert.ok(await modal.evaluate(el => el.scrollWidth <= el.clientWidth))
  await modal.getByRole('button', { name: 'Garder et envoyer ma version' }).click()
  await modal.getByText('Séance envoyée vers PRONOTE.', { exact: true }).waitFor()
  assert.deepEqual(calls.slice(calls.indexOf('write')), ['write', 'sync'])
})

test('les deux actualisations relisent uniquement les séances signalées et conservent les vrais brouillons', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const lessons = ['Triangles', 'Fractions', 'Angles', 'Construction', 'Géométrie']
  const portal = 'https://college.example.invalid/pronote/professeur.html'
  const items = lessons.map(id => ({ id, revision: 1, deleted: false, data: {
    kind: 'lesson', title: id, schoolId: 'college', schoolPortal: portal, start: new Date().toISOString(),
    fromFeed: true, journalRefreshNeeded: id === 'Construction'
  } }))
  const reads: string[] = []
  const pending = new Set(lessons.slice(0, 3))
  let calendars = 0, remoteMatches = false, reject = false
  await page.route(new URL('/api/**', origin).href, (route) => {
    const req = route.request(), path = new URL(req.url()).pathname
    if (path === '/api/integrations/teacher' && req.method() === 'POST') {
      const body = req.postDataJSON()
      assert.equal(body.action, 'read')
      if (body.preferCalendar === true) {
        assert.equal(body.itemId, lessons[0])
        return route.fulfill({ json: { item: items[0], fields: {} } })
      }
      assert.equal(body.nativeOnly, true)
      reads.push(body.itemId)
      if (body.itemId === 'Construction') {
        const item = items.find(row => row.id === body.itemId)!
        item.data.journalRefreshNeeded = false
        item.revision++
      }
      if (reject) {
        return route.fulfill({ status: 429, json: { data: { message: 'PRONOTE limite les lectures.' } } })
      }
      if (body.itemId !== 'Angles' || remoteMatches) {
        pending.delete(body.itemId)
      }
      return route.fulfill({ json: { provider: 'device', fields: { content: { state: pending.has(body.itemId) ? 'write' : 'equal' } } } })
    }
    if (path.endsWith('/pronote/refresh')) {
      calendars++
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' }, '/api/items': { items },
      '/api/integrations/teacher': { schools: [{ portal, label: 'Collège' }], portal },
      '/api/integrations/pronote': { connected: true, linkedSchool: true, lastRefresh: Date.now() },
      '/api/integrations/pronote/refresh': { changed: 0 },
      '/api/integrations/journal/sync': { status: 'ready', pending: pending.size, pendingItems: [...pending], conflicts: 0 }
    }
    return route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: 'Rafraîchir la liste des cours PRONOTE' }).click()
  await page.getByText('Vos cours PRONOTE sont à jour.').waitFor()
  assert.equal(calendars, 1)
  assert.deepEqual(reads, lessons.slice(0, 4))
  await page.getByRole('link', { name: 'PRONOTE', exact: true }).click()
  const refresh = page.getByRole('button', { name: 'Actualiser le cahier' })
  await page.getByRole('button', { name: /Angles.*Modification locale/ }).waitFor()
  reject = true
  await refresh.click()
  await page.getByRole('alert').filter({ hasText: 'PRONOTE limite les lectures.' }).waitFor()
  assert.deepEqual([...pending], ['Angles'])
  reject = false
  remoteMatches = true
  await refresh.click()
  await page.getByText('Votre cahier est à jour avec PRONOTE.').waitFor()
  assert.equal(await page.getByRole('button', { name: /Modification locale/ }).count(), 0)
  assert.deepEqual(reads, [...lessons.slice(0, 4), 'Angles', 'Angles'])
  assert.equal(calendars, 1)
})

test('la résolution groupée du cahier confirme le nombre de conflits et recharge une liste périmée', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const portal = 'https://college.example.invalid/pronote/professeur.html'
  const items = ['6e 2', '4D', '5e 1', '3e A'].map((group, i) => ({
    id: 'lesson-' + i, revision: 3, deleted: false,
    data: { kind: 'lesson', title: 'Mathématiques', group, schoolId: 'college', schoolPortal: portal, start: new Date(2026, 10, 9 + i, 9, 15).toISOString() }
  }))
  const resolutions: unknown[] = []
  let count = 2
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const request = route.request(), path = new URL(request.url()).pathname
    if (path.endsWith('/journal/resolve-all')) {
      resolutions.push(request.postDataJSON())
      if (count === 2) {
        count = 3
        return route.fulfill({ status: 409, json: { data: { message: 'La liste des séances a changé.' } } })
      }
      count = 0
      return route.fulfill({ json: { resolved: 3 } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' }, '/api/items': { items },
      '/api/integrations/teacher': { schools: [{ portal, label: 'Collège' }], portal },
      '/api/integrations/pronote': { connected: true, linkedSchool: true, lastRefresh: Date.now() },
      '/api/integrations/journal/sync': { status: 'ready', pending: 1, pendingItems: ['lesson-3'], conflicts: count },
      '/api/integrations/journal/conflicts': {
        version: 'v' + count,
        conflicts: items.slice(0, count).map(item => ({ itemId: item.id, revision: 3, remoteVersion: 'reviewed', local: {}, remote: {} }))
      }
    }
    return route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet/pronote')
  const remote = page.getByRole('button', { name: 'Garder PRONOTE pour tous' })
  const local = page.getByRole('button', { name: 'Garder Café Latte pour tous' })
  await page.getByText('2 séances à départager').waitFor()
  for (const width of [1440, 360]) {
    await page.setViewportSize({ width, height: 900 })
    const bounds = (await remote.boundingBox())!
    assert.ok(bounds.x > 0 && bounds.x + bounds.width < width)
    assert.equal((await local.boundingBox())!.width, bounds.width)
  }
  await remote.click()
  const dialog = page.getByRole('dialog')
  await dialog.getByText('Garder PRONOTE pour les 2 séances ?').waitFor()
  await dialog.getByRole('button', { name: 'Annuler' }).click()
  assert.deepEqual(resolutions, [])
  await remote.click()
  await dialog.getByRole('button', { name: 'Garder PRONOTE' }).click()
  await page.getByText('3 séances à départager').waitFor()
  await page.getByRole('alert').filter({ hasText: 'La liste des séances a changé.' }).waitFor()
  await local.click()
  await dialog.getByRole('button', { name: 'Garder Café Latte' }).click()
  await page.getByText('Version Café Latte conservée pour 3 séances.').waitFor()
  assert.deepEqual(resolutions, [{ version: 'v2', choice: 'remote' }, { version: 'v3', choice: 'local' }])
  assert.equal(await remote.count(), 0)
  assert.equal(await page.getByRole('button', { name: /Modification locale/ }).count(), 1)
})

test('le cahier affiche le bilan avant les séances et rétablit uniquement la version confirmée', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const portal = 'https://college.example.invalid/pronote/professeur.html'
  const items = Array.from({ length: 15 }, (_, i) => ({
    id: 'lesson-' + i, revision: 3, deleted: false,
    data: { kind: 'lesson', title: 'Mathématiques - 6e 2', group: '6e 2', schoolId: 'college', schoolPortal: portal, start: new Date(2026, 11, 8 + i, 16, 7).toISOString() }
  }))
  const pending = new Set(items.map(item => item.id))
  const resolutions: unknown[] = []
  const version = { itemId: 'lesson-0', revision: 3, remoteVersion: 'reviewed' }
  const message = 'PRONOTE demande de renouveler la liaison de cet établissement.'
  let releaseRead!: () => void, releaseRestore!: () => void
  const reading = new Promise<void>(resolve => (releaseRead = resolve))
  const restoring = new Promise<void>(resolve => (releaseRestore = resolve))
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const request = route.request(), path = new URL(request.url()).pathname
    if (path.endsWith('/teacher') && request.method() === 'POST') {
      assert.equal(request.postDataJSON().action, 'read')
      await reading
      return route.fulfill({ status: 409, json: { data: { code: 'teacher_login_required', portal, message } } })
    }
    if (path.endsWith('/journal/resolve')) {
      resolutions.push(request.postDataJSON())
      await restoring
      pending.delete(version.itemId)
      return route.fulfill({ json: { ok: true } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' }, '/api/items': { items },
      '/api/integrations/teacher': { schools: [{ portal, label: 'Collège' }], portal },
      '/api/integrations/pronote': { connected: true, linkedSchool: true, lastRefresh: Date.now() },
      '/api/integrations/journal/sync': { status: 'ready', pending: pending.size, pendingItems: [...pending], conflicts: 0 },
      '/api/integrations/journal/comparison/lesson-0': {
        ...version, sections: [{ field: 'content', conflict: false, differences: [
          { label: 'Titre', local: 'Concours Castor : Entraînement', remote: 'Fraction partage : Proportions et pourcentages' }
        ] }]
      }
    }
    return route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet/pronote')
  const refresh = page.getByRole('button', { name: 'Actualiser le cahier' })
  const lessons = page.getByRole('button', { name: /Modification locale/ })
  await lessons.first().click()
  assert.equal(await lessons.first().getByText('Mathématiques', { exact: true }).count(), 1)
  assert.equal(await lessons.first().getByText('6e 2', { exact: true }).count(), 1)
  assert.equal(await lessons.first().getByText('16:07', { exact: true }).count(), 1)
  assert.equal(await lessons.first().locator('.lesson-name svg[aria-hidden="true"]').count(), 2)
  const restore = page.getByRole('button', { name: 'Rétablir la version PRONOTE' })
  await restore.waitFor()
  await refresh.click()
  await page.getByRole('status').filter({ hasText: 'Actualisation du cahier…' }).waitFor()
  assert.equal(await refresh.getAttribute('aria-busy'), 'true')
  assert.equal(await restore.isDisabled(), true)
  releaseRead()
  const alert = page.getByRole('alert').filter({ hasText: message })
  await alert.waitFor()
  for (const width of [1440, 360]) {
    await page.setViewportSize({ width, height: 900 })
    const bounds = (await alert.boundingBox())!
    assert.ok((await refresh.boundingBox())!.y < bounds.y)
    assert.ok(bounds.y + bounds.height < (await lessons.first().boundingBox())!.y)
    assert.ok(await restore.evaluate(el => el.getBoundingClientRect().right <= innerWidth))
  }
  const dialog = page.getByRole('dialog', { name: 'Rétablir la version PRONOTE ?' })
  await restore.click()
  assert.match(await dialog.innerText(), /Mathématiques \(6e 2\)\n8 décembre 2026/)
  await dialog.getByRole('button', { name: 'Annuler' }).click()
  assert.deepEqual(resolutions, [])
  await restore.click()
  await dialog.getByRole('button', { name: 'Rétablir', exact: true }).click()
  await page.getByRole('status').filter({ hasText: 'Mise à jour de la séance…' }).waitFor()
  assert.equal(await refresh.isDisabled(), true)
  assert.equal(await restore.isDisabled(), true)
  releaseRestore()
  await page.getByText('Version PRONOTE rétablie dans le carnet.').waitFor()
  assert.deepEqual(resolutions, [{ ...version, choice: 'restore' }])
  assert.equal(await lessons.count(), items.length - 1)
  assert.equal(await alert.count(), 0)
})

test('le rafraîchissement poursuit les relectures après un créneau introuvable et distingue le succès complet', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ reducedMotion: 'no-preference' })
  const items = ['Triangles', 'Fractions'].map(id => ({
    id, revision: 1, data: { kind: 'lesson', title: id, schoolId: 'college', start: new Date().toISOString() }
  }))
  const pending = new Set(items.map(item => item.id))
  const reads: string[] = []
  let release!: () => void
  const gate = new Promise<void>((resolve) => {
    release = resolve
  })
  let first = true
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const req = route.request(), path = new URL(req.url()).pathname
    if (path.endsWith('/pronote/refresh')) {
      await gate
    }
    if (path.endsWith('/teacher') && req.method() === 'POST') {
      const { action, itemId, nativeOnly } = req.postDataJSON()
      assert.equal(action, 'read')
      if (nativeOnly) {
        reads.push(itemId)
        if (first && itemId === 'Triangles') {
          return route.fulfill({ status: 409, json: { data: { code: 'journal_unreadable', message: 'Créneau introuvable.' } } })
        }
        pending.delete(itemId)
      }
      return route.fulfill({ json: { provider: 'device', fields: {} } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'prof@example.invalid' }, '/api/items': { items },
      '/api/integrations/pronote': { connected: true, lastRefresh: Date.now() },
      '/api/integrations/pronote/refresh': { changed: 0 },
      '/api/integrations/journal/sync': { pending: pending.size, pendingItems: [...pending], conflicts: 0 }
    }
    return route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet')
  const refresh = page.getByRole('button', { name: 'Rafraîchir la liste des cours PRONOTE' })
  await refresh.click()
  assert.equal(await refresh.getAttribute('aria-busy'), 'true')
  const icon = refresh.locator('svg')
  assert.notEqual(await icon.evaluate(el => getComputedStyle(el).animationName), 'none')
  await page.emulateMedia({ reducedMotion: 'reduce' })
  assert.equal(await icon.evaluate(el => getComputedStyle(el).animationName), 'none')
  release()
  const toast = page.locator('.toast[role="status"]')
  await toast.filter({ hasText: /Emploi du temps actualisé.*Triangles.*reste à vérifier/ }).waitFor()
  assert.deepEqual(reads, ['Triangles', 'Fractions'])
  assert.equal(await page.getByRole('alert').count(), 0)
  first = false
  await refresh.click()
  await toast.filter({ hasText: 'Vos cours PRONOTE sont à jour.' }).waitFor()
  assert.deepEqual(reads, ['Triangles', 'Fractions', 'Triangles'])
  assert.equal(await refresh.getAttribute('aria-busy'), 'false')
})

test('la bibliothèque filtre les ressources PRONOTE et le presse-papiers conserve le fichier sélectionné', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  const start = new Date()
  start.setHours(10, 0, 0, 0)
  const records = ['Source', 'Destination'].map((title, i) => ({
    id: 'library-' + i, deleted: false, revision: 1, data: { kind: 'lesson', title, schoolId: 'college', start: start.toISOString() }
  }))
  const file = { label: 'Géométrie.pdf', providerName: 'Géométrie.pdf', libraryId: 'recent' }
  const edits: string[] = []
  const resources = [
    { attachment: file, date: '2026-12-05', manageable: true, sameClass: true, sameSubject: true },
    { attachment: { ...file, libraryId: 'old' }, date: '2026-10-01', manageable: true, sameClass: false, sameSubject: true },
    { attachment: { label: 'Simulation', libraryId: 'link', url: 'https://example.org/tracer' }, sameClass: true, sameSubject: true }
  ]
  resources.push({ attachment: { label: 'Consigne.pdf', providerName: 'Consigne.pdf', libraryId: 'consigne' }, date: '2026-12-01', manageable: true, sameClass: true, sameSubject: true })
  let saved: { assignments: { text: string, attachments: { label: string }[] }[], attachments: { label: string }[] } | undefined
  const previews: unknown[] = []
  let requests = 0
  await page.route(new URL('/api/**', origin).href, (route) => {
    const path = new URL(route.request().url()).pathname
    let body: unknown = {}
    if (path.endsWith('/auth/me')) {
      body = { email: 'prof@example.invalid' }
    }
    if (path.endsWith('/items')) {
      body = { items: records }
    }
    if (path === '/api/items/library-1' && route.request().method() !== 'GET') {
      saved = route.request().postDataJSON().data
      body = { item: { ...records[1], revision: 2, data: saved } }
    }
    if (path === '/api/files' && route.request().method() === 'POST') {
      body = { id: createHash('sha256').update(route.request().postDataBuffer()!).digest('hex') }
    }
    if (path.endsWith('/integrations/teacher') && route.request().method() === 'POST') {
      const input = route.request().postDataJSON()
      if (input.action === 'library') {
        if (input.edit) {
          const edit = input.edit
          edits.push(edit.operation)
          if (edit.operation === 'rename') {
            assert.equal(edit.file.libraryId, 'recent')
            assert.equal(edit.name, 'Construction.pdf')
            file.label = file.providerName = edit.name
          }
          else {
            assert.equal(edit.file.libraryId, 'old')
            resources.splice(1, 1)
          }
        }
        else {
          requests++
        }
        body = { resources, attached: [] }
      }
      if (input.action === 'resource') {
        previews.push(input)
        body = { name: file.label, bytes: 'JVBERi0xLjQ=' }
      }
      if (input.action === 'read') {
        body = { journalAccess: 'editable', fields: {} }
      }
    }
    return route.fulfill({ json: body })
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: /Source/ }).first().click()
  const editor = page.getByRole('dialog').first()
  await editor.getByRole('button', { name: 'Joindre un fichier' }).click()
  const picker = page.getByRole('dialog', { name: 'Joindre un fichier' })
  await picker.getByRole('searchbox').fill('geometrie')
  await picker.getByText('Filtres', { exact: true }).click()
  await picker.getByLabel('Même classe ou groupe').check()
  assert.equal(await picker.getByRole('button', { name: /^Géométrie.pdf/ }).count(), 1)
  await picker.getByRole('button', { name: /^Géométrie.pdf/ }).click()
  await editor.getByRole('button', { name: 'Joindre un fichier' }).click()
  const manage = page.getByRole('dialog', { name: 'Gérer la ressource' })
  await picker.getByRole('button', { name: 'Gérer Géométrie.pdf' }).first().click()
  await manage.getByLabel(/Nom dans PRONOTE/).fill('Construction')
  await manage.getByRole('button', { name: 'Renommer' }).click()
  await picker.getByText('Ressource renommée dans PRONOTE.').waitFor()
  await picker.getByRole('button', { name: 'Gérer Géométrie.pdf' }).click()
  await manage.getByRole('button', { name: 'Supprimer', exact: true }).click()
  const confirm = page.getByRole('dialog', { name: 'Supprimer de la bibliothèque ?' })
  await confirm.getByRole('button', { name: 'Annuler' }).click()
  assert.deepEqual(edits, ['rename'])
  await manage.getByRole('button', { name: 'Supprimer', exact: true }).click()
  await confirm.getByRole('button', { name: 'Supprimer', exact: true }).click()
  await picker.getByText('Ressource supprimée de PRONOTE.').waitFor()
  assert.deepEqual(edits, ['rename', 'delete'])
  await picker.getByRole('button', { name: 'Fermer' }).click()
  await editor.getByRole('button', { name: 'Ajouter un lien', exact: true }).click()
  await page.getByRole('dialog', { name: 'Ajouter un lien' }).getByRole('button', { name: /Simulation/ }).click()
  assert.equal(requests, 1)
  await editor.getByRole('button', { name: 'Copier le contenu' }).click()
  await editor.getByText(/Contenu copié/).waitFor()
  await editor.getByRole('button', { name: 'Fermer' }).click()
  await page.getByRole('dialog', { name: 'Quitter la fiche ?' }).getByRole('button', { name: 'Quitter', exact: true }).click()
  await page.getByRole('dialog').waitFor({ state: 'hidden' })
  await page.getByRole('button', { name: /Destination/ }).first().click()
  await editor.getByRole('button', { name: 'Coller le contenu' }).click()
  await editor.getByText('Contenu ajouté au brouillon.').waitFor()
  const options = editor.getByRole('button', { name: 'Options de collage' })
  await options.evaluate(button => button.scrollIntoView({ block: 'center', behavior: 'instant' }))
  await options.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))
  await options.click()
  await page.getByRole('menuitem', { name: 'Coller et remplacer' }).click()
  await editor.getByText('Contenu remplacé dans le brouillon.').waitFor()
  assert.equal(await editor.getByText(file.label, { exact: true }).count(), 1)
  assert.equal(await editor.getByText('Simulation', { exact: true }).count(), 1)
  await Promise.all([
    page.waitForResponse(r => r.url().endsWith('/integrations/teacher') && r.request().postDataJSON()?.action === 'resource'),
    editor.getByRole('button', { name: /Aperçu/ }).click()
  ])
  assert.deepEqual(previews, [{ action: 'resource', itemId: 'library-1', name: file.label, libraryId: 'recent' }])
  await editor.getByRole('button', { name: 'Travail à faire' }).click()
  await editor.getByRole('button', { name: 'Ajouter un devoir' }).click()
  const work = editor.locator('.assignment-row')
  await work.getByRole('button', { name: 'Joindre un fichier' }).click()
  await picker.getByRole('button', { name: 'Sélection multiple' }).click()
  await picker.getByRole('button', { name: /^Construction.pdf/ }).click()
  await picker.getByRole('searchbox').fill('consigne')
  await picker.getByRole('button', { name: /^Consigne.pdf/ }).click()
  await picker.getByRole('button', { name: 'Joindre la sélection (2)' }).click()
  const localFiles = ['Énoncé.txt', 'Annexe.txt'].map(name => ({ name, mimeType: 'text/plain', buffer: Buffer.from(name) }))
  await work.locator('input[type=file]').setInputFiles(localFiles)
  await work.getByText('Annexe.txt', { exact: true }).waitFor()
  await editor.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await editor.waitFor({ state: 'hidden' })
  assert.deepEqual(saved?.assignments[0]?.attachments.map(f => f.label), [file.label, 'Consigne.pdf', ...localFiles.map(f => f.name)])
  assert.equal(saved?.assignments[0]?.text, '')
  assert.deepEqual(saved?.attachments.map(f => f.label), [file.label, 'Simulation'])
})

for (const openReminder of [false, true]) {
  test('la relecture PRONOTE conserve la position dans la séance ' + (openReminder ? 'avec un champ actif' : 'pendant la lecture'), async (t) => {
    const browser = await chromium.launch({ channel: 'chromium' })
    t.after(() => browser.close())
    const page = await browser.newPage({ viewport: { width: 1000, height: 640 } })
    const record = {
      id: 'scroll-lesson', revision: 1, deleted: false,
      data: { kind: 'lesson', title: 'Mathématiques', schoolId: 'college', start: new Date().toISOString(), content: 'Avant' }
    }
    const fresh = { ...record, revision: 2, data: { ...record.data, content: 'Après', lessonTitle: 'Triangles' } }
    let release!: () => void
    const gate = new Promise<void>((resolve) => {
      release = resolve
    })
    await page.route(new URL('/api/**', origin).href, async (route) => {
      const request = route.request(), path = new URL(request.url()).pathname
      if (path.endsWith('/integrations/teacher') && request.method() === 'POST' && request.postDataJSON().action === 'read') {
        await gate
        return route.fulfill({ json: { fields: {}, item: fresh } })
      }
      const responses: Record<string, unknown> = {
        '/api/auth/me': { email: 'demo@example.invalid' },
        '/api/items': { items: [record] },
        '/api/instance': { offer: { mode: 'free' } },
        '/api/integrations/teacher': { schools: [] }
      }
      await route.fulfill({ json: responses[path] ?? {} })
    })
    await page.goto(origin + '/carnet')
    const lesson = page.getByRole('button', { name: /Mathématiques/ }).first()
    await lesson.click()
    const dialog = page.getByRole('dialog')
    const text = dialog.getByRole('textbox', { name: 'Contenu de la séance' })
    assert.equal(await text.innerText(), 'Avant')
    const disclosure = dialog.getByText('Calendrier et rappel', { exact: true })
    const reminder = dialog.getByRole('combobox', { name: 'Rappel du calendrier' })
    if (openReminder) {
      await disclosure.click()
      await reminder.focus()
    }
    else {
      await disclosure.scrollIntoViewIfNeeded()
    }
    const scroll = () => dialog.locator('.entry-form').evaluate(form => form.parentElement!.scrollTop)
    const before = await scroll()
    assert.ok(before > 100)
    release()
    await page.waitForFunction(() => document.querySelector('.lesson-prose [role="textbox"]')?.textContent === 'Après')
    assert.ok(Math.abs(await scroll() - before) <= 1, 'La fiche doit rester à la même position.')
    assert.equal(await reminder.isVisible(), openReminder)
    if (openReminder) {
      assert.equal(await reminder.evaluate(el => el === document.activeElement), true)
    }
    assert.equal(await dialog.getByLabel('Titre de la séance').inputValue(), 'Triangles')
    assert.equal(await dialog.getByRole('button', { name: 'Abandonner le brouillon' }).count(), 0)
    await dialog.getByRole('button', { name: 'Fermer', exact: true }).click()
    await lesson.click()
    await text.waitFor()
    assert.equal(await scroll(), 0)
  })
}

test('une relecture différée ouvre immédiatement la fiche et préserve le brouillon', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const start = new Date()
  start.setHours(10, 0, 0, 0)
  const record = {
    id: 'preview-lesson', revision: 1, deleted: false,
    data: { kind: 'lesson', title: 'Cours de géométrie', lessonTitle: 'Cercles', schoolId: 'college', start: start.toISOString() }
  }
  const fresh = { ...record, revision: 2, data: { ...record.data, lessonTitle: 'Triangles' } }
  let release!: () => void
  const gate = new Promise<void>((resolve) => {
    release = resolve
  })
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const path = new URL(route.request().url()).pathname
    let body: unknown = {}
    if (path.endsWith('/auth/me')) {
      body = { email: 'demo@example.invalid' }
    }
    if (path.endsWith('/items')) {
      body = { items: [record] }
    }
    if (path.endsWith('/instance')) {
      body = { offer: { mode: 'free' } }
    }
    if (path.endsWith('/integrations/teacher')) {
      body = { schools: [] }
      if (route.request().method() === 'POST' && route.request().postDataJSON().action === 'read') {
        await gate
        body = { fields: {}, item: fresh }
      }
    }
    await route.fulfill({ json: body })
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: /Cours de géométrie/ }).click()
  const title = page.getByLabel('Titre de la séance')
  assert.equal(await title.inputValue(), 'Cercles')
  await title.fill('Mes figures')
  release()
  await page.getByRole('button', { name: 'Revoir la fiche actualisée' }).click()
  assert.equal(await title.inputValue(), 'Triangles')
  await page.getByRole('button', { name: 'Reprendre mes modifications' }).click()
  assert.equal(await title.inputValue(), 'Mes figures')
})

test('un enregistrement interrompu par une relecture reprend sur la version actualisée', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const start = new Date()
  start.setHours(10, 0, 0, 0)
  const record = {
    id: 'resume-lesson', revision: 1, deleted: false,
    data: { kind: 'lesson', title: 'Cours de géométrie', lessonTitle: 'Cercles', schoolId: 'college', start: start.toISOString() }
  }
  const fresh = { ...record, revision: 2, data: { ...record.data, title: 'Cours de géométrie plane' } }
  const writes: { baseRevision: number, data: Record<string, unknown> }[] = []
  let release!: () => void
  const gate = new Promise<void>((resolve) => {
    release = resolve
  })
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const request = route.request(), path = new URL(request.url()).pathname
    if (path === '/api/items/resume-lesson' && request.method() === 'PUT') {
      writes.push(request.postDataJSON())
      return route.fulfill({ json: { item: { ...fresh, revision: 3, data: request.postDataJSON().data } } })
    }
    let body: unknown = {}
    if (path.endsWith('/auth/me')) {
      body = { email: 'demo@example.invalid' }
    }
    if (path.endsWith('/items')) {
      body = { items: [record] }
    }
    if (path.endsWith('/instance')) {
      body = { offer: { mode: 'free' } }
    }
    if (path.endsWith('/integrations/teacher')) {
      body = { schools: [] }
      if (request.method() === 'POST' && request.postDataJSON().action === 'read') {
        await gate
        body = { fields: {}, item: fresh }
      }
    }
    await route.fulfill({ json: body })
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: /Cours de géométrie/ }).click()
  await page.getByLabel('Titre de la séance').fill('Mes figures')
  release()
  await page.getByText('La séance a été actualisée pendant votre saisie.').waitFor()
  await page.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await page.waitForFunction(() => !document.querySelector('.entry-form'))
  assert.equal(writes.length, 1)
  assert.equal(writes[0]?.baseRevision, 2)
  assert.equal(writes[0]?.data.title, 'Cours de géométrie plane')
  assert.equal(writes[0]?.data.lessonTitle, 'Mes figures')
})

test('la demande de code attend le jeton anti-robot', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const email = await mockSignIn(page, 'free')
  await page.route('**/api/instance', route => route.fulfill({ json: { emailLogin: true, turnstileSiteKey: 'public', offer: { mode: 'free', available: true } } }))
  // Stand in for the provider on this local test origin. The test drives only our own client contract.
  await page.route('https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit', route => route.fulfill({
    contentType: 'application/javascript',
    body: `window.turnstile = {render(el, options) {
      const button = document.createElement('button'); button.type = 'button'; button.textContent = 'Valider le test';
      button.onclick = () => options.callback('test-proof'); el.append(button); return 'widget';
    }, remove() {}}`
  }))
  await page.goto(origin + '/connexion')
  await page.getByLabel('Adresse e-mail').fill(email)
  const submit = page.getByRole('button', { name: 'Recevoir un code' })
  assert.equal(await submit.isDisabled(), true)
  await page.getByRole('button', { name: 'Valider le test' }).click()
  const request = page.waitForRequest(r => r.url().endsWith('/api/auth/request'))
  await submit.click()
  assert.deepEqual((await request).postDataJSON(), { email, challengeToken: 'test-proof' })
  await page.getByLabel('Code de connexion').waitFor()
})

test('une erreur de sauvegarde de fiche reste dans son formulaire', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  await mockSignIn(page, 'free')
  await page.route('**/api/auth/me', route => route.fulfill({ json: { email: 'prof@example.invalid' } }))
  const message = 'Enregistrement indisponible.'
  await page.route('**/api/items/*', route => route.fulfill({ status: 422, json: { data: { message } } }))
  await page.goto(origin + '/carnet/seances')
  const header = page.locator('.page-head')
  const create = header.getByRole('button', { name: 'Nouvelle séance' })
  const fromAgenda = header.getByRole('button', { name: 'Depuis l’agenda' })
  await create.waitFor()
  await page.evaluate(() => document.fonts.ready)
  const titleLines = await header.getByRole('heading', { name: 'Mes séances' }).evaluate((heading) => {
    const range = document.createRange()
    range.selectNodeContents(heading)
    return range.getClientRects().length
  })
  assert.equal(titleLines, 1)
  assert.equal((await create.boundingBox())!.y, (await fromAgenda.boundingBox())!.y)
  await create.click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Intitulé de la séance').fill('Triangles')
  await dialog.getByRole('button', { name: 'Enregistrer' }).click()
  await dialog.getByRole('alert').filter({ hasText: message }).locator('svg[aria-hidden="true"]').waitFor()
  await dialog.getByRole('button', { name: 'Fermer' }).click()
  await dialog.waitFor({ state: 'hidden' })
  assert.equal(await page.getByText(message, { exact: true }).count(), 0)
})

test('une fiche sans date peut être associée à deux classes et conservée après retrait des séances', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    if (localStorage.getItem('cafe-latte.local.v1')) {
      return
    }
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify(['6e A', '6e B'].map(group => ({
      id: crypto.randomUUID(), revision: 1, deleted: false,
      data: { kind: 'lesson', title: 'Mathématiques', group, start: '2027-01-11T08:00:00Z' }
    }))))
  })
  await page.goto(origin + '/carnet/seances')
  await page.getByText('Votre bibliothèque de séances est vide.').waitFor()
  const create = page.locator('.page-head').getByRole('button', { name: 'Nouvelle séance' })
  await create.waitFor()
  await create.click()
  await page.getByLabel('Intitulé de la séance').fill('Fractions')
  await page.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  const open = page.getByRole('button', { name: /Fractions/ })
  await open.click()
  await page.locator('.session-links summary').click()
  const count = page.locator('.session-links summary small')
  for (const [index, group] of ['6e A', '6e B'].entries()) {
    await page.getByRole('checkbox', { name: new RegExp(group) }).click()
    await count.filter({ hasText: String(index + 1) }).waitFor()
  }
  await page.reload()
  await open.click()
  await page.locator('.session-links summary').click()
  assert.equal(await page.locator('.session-choice input:checked').count(), 2)
  for (const [index, group] of ['6e A', '6e B'].entries()) {
    await page.getByRole('checkbox', { name: new RegExp(group) }).click()
    await count.filter({ hasText: String(1 - index) }).waitFor()
  }
  await checkSaveActions(page.getByRole('dialog'), 'Supprimer la fiche')
  await page.getByRole('button', { name: 'Fermer', exact: true }).click()
  await page.getByRole('button', { name: 'Fractions', exact: true }).waitFor()
  assert.equal(await page.locator('.course-shelf time').count(), 0)
})

test('le carnet local se supprime après confirmation en préservant les brouillons des comptes', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  let deletions = 0
  page.on('request', (request) => {
    if (request.method() === 'DELETE') {
      deletions++
    }
  })
  await page.goto(origin + '/connexion?carnet=local')
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.waitForURL(origin + '/carnet')
  await page.goto(origin + '/carnet/compte')
  await page.evaluate(async () => {
    localStorage.setItem('cafe-latte.draft.v1:local:one', 'local')
    localStorage.setItem('cafe-latte.draft.v1:other:two', 'other')
    const db = await new Promise<IDBDatabase>((resolve) => {
      const open = indexedDB.open('cafe-latte-documents', 1)
      open.onupgradeneeded = () => open.result.createObjectStore('files')
      open.onsuccess = () => resolve(open.result)
    })
    await new Promise<void>((resolve) => {
      const tx = db.transaction('files', 'readwrite')
      tx.objectStore('files').put(new Blob(['local']), 'd'.repeat(64))
      tx.objectStore('files').put(new Blob(['autre']), 'cafe-latte.draft.v1:other:two/file')
      tx.oncomplete = () => {
        db.close()
        resolve()
      }
    })
  })
  const action = page.getByRole('button', { name: 'Supprimer le carnet local' })
  for (const theme of ['light', 'dark'] as const) {
    await page.emulateMedia({ colorScheme: theme })
    assert.equal(await action.evaluate((button) => {
      const expected = document.createElement('span')
      expected.style.color = 'var(--danger)'
      button.after(expected)
      const matches = getComputedStyle(button).color === getComputedStyle(expected).color
      expected.remove()
      return matches
    }), true, theme)
  }
  await action.click()
  const cancel = page.getByRole('button', { name: 'Annuler' })
  await page.waitForFunction(() => document.activeElement?.textContent?.trim() === 'Annuler')
  await cancel.click()
  assert.equal(await page.evaluate(() => localStorage.getItem('cafe-latte.local.created')), '1')
  await action.click()
  await page.getByRole('button', { name: 'Supprimer définitivement' }).click()
  await page.getByRole('status').filter({ hasText: 'Votre carnet local a été supprimé.' }).waitFor()
  const result = await page.evaluate(async () => {
    const keys = await new Promise<IDBValidKey[]>((resolve) => {
      const open = indexedDB.open('cafe-latte-documents')
      open.onsuccess = () => {
        const db = open.result
        const request = db.transaction('files').objectStore('files').getAllKeys()
        request.onsuccess = () => {
          db.close()
          resolve(request.result)
        }
      }
    })
    return [keys, localStorage.getItem('cafe-latte.draft.v1:local:one'), localStorage.getItem('cafe-latte.draft.v1:other:two'), localStorage.getItem('cafe-latte.local.created')]
  })
  assert.deepEqual(result, [['cafe-latte.draft.v1:other:two/file'], null, 'other', null])
  assert.equal(deletions, 0)
})

test('supprimer le compte en ligne conserve le carnet local de ce navigateur', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const owner = 'prof@example.invalid'
  let deleted = false
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const path = new URL(route.request().url()).pathname
    if (path === '/api/auth/account') {
      assert.equal(route.request().method(), 'DELETE')
      assert.deepEqual(route.request().postDataJSON(), { confirmEmail: owner })
      assert.equal(route.request().headers()['x-cafe-account'], owner)
      deleted = true
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: owner, accountId: 'original' },
      '/api/items': { items: [] },
      '/api/integrations/teacher': { schools: [] },
      '/api/billing': { enabled: false }
    }
    await route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet/compte')
  await page.getByRole('button', { name: 'Supprimer mon compte' }).waitFor()
  await page.evaluate(() => {
    localStorage.setItem('cafe-latte.local.created', '1')
    localStorage.setItem('cafe-latte.draft.v1:prof%40example.invalid:test', 'brouillon')
  })
  await page.getByRole('button', { name: 'Supprimer mon compte' }).click()
  const dialog = page.getByRole('dialog')
  assert.ok((await dialog.innerText()).includes(owner))
  await dialog.getByRole('button', { name: 'Supprimer définitivement' }).click()
  await page.getByRole('status').filter({ hasText: 'Votre compte a été supprimé.' }).waitFor()
  assert.equal(deleted, true)
  assert.deepEqual(await page.evaluate(() => [
    localStorage.getItem('cafe-latte.local.created'),
    localStorage.getItem('cafe-latte.draft.v1:prof%40example.invalid:test')
  ]), ['1', null])
})

test('fermer une seconde fiche intacte ne supprime pas le brouillon de l’autre onglet', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const context = await browser.newContext()
  const a = await context.newPage()
  const b = await context.newPage()
  await a.goto(origin + '/connexion?carnet=local')
  await a.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await a.waitForURL(origin + '/carnet')
  await a.evaluate(() => {
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{
      id: 'test', revision: 1, deleted: false, data: { kind: 'lesson', title: 'Maths', start: new Date().toISOString() }
    }]))
  })
  const open = (page: Page) => page.locator('[data-lesson-id="test"]').first().click()
  const close = (page: Page) => page.getByRole('dialog').getByRole('button', { name: 'Fermer', exact: true }).click()
  for (const page of [a, b]) {
    await page.goto(origin + '/carnet')
    await open(page)
  }
  await a.getByLabel('Titre de la séance').fill('Triangles')
  await close(a)
  await a.getByRole('button', { name: 'Quitter', exact: true }).click()
  await close(b)
  await b.getByRole('dialog').waitFor({ state: 'hidden' })
  await open(a)
  assert.equal(await a.getByLabel('Titre de la séance').inputValue(), 'Triangles')

  await open(b)
  await a.getByLabel('Titre de la séance').fill('Angles')
  await b.getByLabel('Titre de la séance').fill('Fractions')
  await b.getByText(/autre onglet/).waitFor()
  await b.getByRole('button', { name: 'Abandonner le brouillon' }).click()
  await b.getByRole('button', { name: 'Abandonner', exact: true }).click()
  await open(b)
  assert.equal(await b.getByLabel('Titre de la séance').inputValue(), 'Angles')
})

test('la disposition de classe est protégée en quittant la rubrique ou le carnet', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.goto(origin + '/connexion?carnet=local')
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.getByRole('link', { name: 'Écran de classe', exact: true }).click()
  const title = page.getByLabel('Nom de l’écran')
  await title.fill('Mes consignes')
  for (const action of [
    page.getByRole('link', { name: 'Agenda', exact: true }),
    page.getByRole('button', { name: 'Fermer le carnet local' })
  ]) {
    await action.click()
    await page.getByRole('button', { name: 'Annuler', exact: true }).click({ timeout: 4000 })
    assert.equal(await title.inputValue(), 'Mes consignes')
  }
  await page.getByRole('link', { name: 'Agenda', exact: true }).click()
  await page.getByRole('button', { name: 'Abandonner', exact: true }).click()
  await page.waitForURL(origin + '/carnet')
  await page.getByRole('link', { name: 'Écran de classe', exact: true }).click()
  await title.fill('Mes nouvelles consignes')
  await page.getByRole('button', { name: 'Fermer le carnet local' }).click()
  await page.getByRole('button', { name: 'Abandonner', exact: true }).click()
  await page.getByRole('button', { name: 'Retrouver mon carnet local' }).waitFor({ timeout: 10000 })
})

test('une nouvelle séance reprend sa fréquence et sa fin de répétition avec le brouillon', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.goto(origin + '/connexion?carnet=local')
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  const add = page.getByRole('button', { name: 'Ajouter', exact: true }).first()
  await add.click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Matière ou intitulé du cours').fill('Sciences')
  await choose(dialog, 'Répétition', 'Chaque semaine')
  await dialog.getByLabel('Jusqu’au').fill('2031-02-13')
  await dialog.getByRole('button', { name: 'Fermer', exact: true }).click()
  await page.getByRole('button', { name: 'Quitter', exact: true }).click()
  await add.click()
  assert.equal(await chosen(dialog, 'Répétition'), 'Chaque semaine')
  assert.equal(await dialog.getByLabel('Jusqu’au').inputValue(), '2031-02-13')
})

test('une série interrompue reprend après rechargement sans dupliquer les cours déjà créés', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  const items = new Map<string, { id: string, revision: number, data: { start: string }, deleted: boolean }>()
  let writes = 0
  await page.route(new URL('/api/**', origin).href, async (route) => {
    const req = route.request(), path = new URL(req.url()).pathname
    if (path.startsWith('/api/items/') && req.method() === 'PUT') {
      const id = path.split('/').pop()!, { data, baseRevision, deleted } = req.postDataJSON()
      assert.equal(baseRevision, 0)
      const item = { id, data, deleted, revision: 1 }
      const previous = items.get(id)
      if (previous) {
        assert.deepEqual(previous, item)
      }
      items.set(id, item)
      if (++writes === 3) {
        // The server committed the third occurrence but the response never reached the notebook.
        return route.abort()
      }
      return route.fulfill({ json: { item } })
    }
    const responses: Record<string, unknown> = {
      '/api/auth/me': { email: 'test@example.invalid' },
      '/api/items': { items: [...items.values()] },
      '/api/integrations/teacher': { schools: [] },
      '/api/integrations/pronote': { connected: false },
      '/api/instance': { emailLogin: true, offer: { mode: 'free', available: true } }
    }
    return route.fulfill({ json: responses[path] ?? {} })
  })
  await page.goto(origin + '/carnet')
  const add = page.getByRole('button', { name: 'Ajouter', exact: true }).first()
  await add.click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Matière ou intitulé du cours').fill('Sciences')
  await choose(dialog, 'Répétition', 'Chaque semaine')
  const end = new Date(await dialog.getByLabel('Début').inputValue())
  end.setDate(end.getDate() + 22)
  await dialog.getByLabel('Jusqu’au').fill(end.toISOString().slice(0, 10))
  const confirm = dialog.getByRole('button', { name: 'Ajouter 4 cours' })
  const failure = page.waitForEvent('requestfailed', request => request.method() === 'PUT')
  await confirm.click()
  await failure
  assert.equal(items.size, 3)
  await page.reload()
  await add.click()
  await confirm.click()
  await dialog.waitFor({ state: 'hidden' })
  assert.equal(items.size, 4)
  assert.equal(new Set([...items.values()].map(item => item.data.start)).size, 4)
})

test('l’éditeur de séance conserve la mise en forme du collage HTML après réouverture', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.goto(origin + '/connexion?carnet=local')
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.getByRole('button', { name: 'Ajouter', exact: true }).first().click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Matière ou intitulé du cours').fill('Géométrie')
  const content = dialog.getByRole('textbox', { name: 'Contenu de la séance' })
  await content.click()
  await content.evaluate((element) => {
    const data = new DataTransfer()
    data.setData('text/html', '<ol><li><p><strong>Aire</strong> en cm<sup>2</sup></p></li><li><p>Périmètre</p></li></ol>')
    data.setData('text/plain', 'Aire en cm2\nPérimètre')
    element.dispatchEvent(new ClipboardEvent('paste', { clipboardData: data, bubbles: true, cancelable: true }))
  })
  await page.keyboard.press('End')
  await page.keyboard.press('Enter')
  await page.keyboard.type('Volume')
  await dialog.getByRole('button', { name: 'Liste à puces' }).click()
  assert.equal(await content.locator('ul li').count(), 3)
  await page.keyboard.press('Control+z')
  assert.equal(await content.locator('ol li').count(), 3)
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await dialog.waitFor({ state: 'hidden' })
  await page.reload()
  await page.locator('[data-lesson-id]').first().click()
  await content.waitFor()
  assert.deepEqual(await content.locator('ol li').allTextContents(), ['Aire en cm2', 'Périmètre', 'Volume'])
  assert.equal(await content.locator('strong').innerText(), 'Aire')
  assert.equal(await content.locator('sup').innerText(), '2')
})

test('l’éditeur de séance applique les styles à la sélection et les conserve après réouverture', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  await page.goto(origin + '/connexion?carnet=local')
  const button = (name: string) => page.getByRole('button', { name, exact: true })
  await button('Ouvrir le carnet local').click()
  await button('Ajouter').first().click()
  const dialog = page.getByRole('dialog').first()
  await dialog.getByLabel('Matière ou intitulé du cours').fill('Sciences')
  const content = dialog.getByRole('textbox', { name: 'Contenu de la séance' })
  await content.click()
  const toolbar = dialog.getByRole('group', { name: 'Mise en forme', exact: true })
  const more = button('Afficher plus d’outils')
  assert.equal(await more.getAttribute('aria-expanded'), 'false')
  assert.equal(await button('Couleur du texte').isVisible(), false)
  const rows = () => toolbar.locator('button:visible').evaluateAll(buttons =>
    new Set(buttons.map(b => Math.round(b.getBoundingClientRect().top))).size)
  assert.equal(await rows(), 1)
  await content.evaluate((element) => {
    const data = new DataTransfer()
    data.setData('text/html', '<h2>Aires</h2><p>Tracer</p>')
    data.setData('text/plain', 'Aires\nTracer')
    element.dispatchEvent(new ClipboardEvent('paste', { clipboardData: data, bubbles: true, cancelable: true }))
  })
  assert.equal(await content.locator('h2').textContent(), 'Aires')
  await page.keyboard.press('Shift+Home')
  await more.click()
  const less = button('Masquer les outils supplémentaires')
  assert.equal(await less.getAttribute('aria-expanded'), 'true')
  assert.equal(await rows(), 2)
  await button('Couleur du texte').click()
  await button('Bleu').click()
  await button('Surlignage').click()
  await button('Jaune').click()
  await button('Style de paragraphe').click()
  await page.getByRole('menuitem', { name: 'Sous-titre' }).click()
  await button('Alignement').click()
  await page.getByRole('menuitem', { name: 'Centrer' }).click()
  const styled = content.locator('h3 .lesson-background .lesson-color')
  assert.equal(await styled.innerText(), 'Tracer')
  await button('Effacer les styles du texte').click()
  assert.equal(await styled.count(), 0)
  await button('Annuler la dernière modification').click()
  assert.equal(await styled.count(), 1)
  await button('Rétablir la dernière modification').click()
  assert.equal(await styled.count(), 0)
  await button('Annuler la dernière modification').click()
  await less.click()
  assert.equal(await rows(), 1)
  await button('Enregistrer').click()
  await dialog.waitFor({ state: 'hidden' })
  await page.reload()
  await page.locator('[data-lesson-id]').first().click()
  assert.equal(await styled.innerText(), 'Tracer')
  assert.equal(await content.locator('h3').evaluate(el => getComputedStyle(el).textAlign), 'center')
  assert.equal(await styled.evaluate(el => el.style.getPropertyValue('--shade')), '#235cad')
  assert.equal(await content.locator('.lesson-background').evaluate(el => el.style.getPropertyValue('--shade')), '#ffe985')
  for (const width of [320, 390, 600, 768, 1280]) {
    await page.setViewportSize({ width, height: 844 })
    assert.equal(await rows(), 1)
    if (await more.isVisible()) {
      await more.click()
      assert.equal(await rows(), 2)
    }
    assert.equal(await button('Alignement').isVisible(), true)
    assert.ok(await toolbar.evaluate(el => el.scrollWidth <= el.clientWidth))
    if (await less.isVisible()) {
      await less.click()
    }
  }
})

test('le carnet local se rouvre et charge l’éditeur pour la première fois sans réseau', async (t) => {
  const worker = await fetch(origin + '/carnet-offline.js')
  if (!worker.ok || !worker.headers.get('content-type')?.includes('javascript')) {
    if (process.env.CAFELATTE_TEST_OFFLINE) {
      assert.fail('Le service worker est absent de la compilation.')
    }
    return t.skip('Le hors-ligne nécessite une compilation de production.')
  }
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const context = await browser.newContext()
  const page = await context.newPage()
  await page.goto(origin + '/connexion?carnet=local')
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.getByText('Disponible hors ligne', { exact: true }).waitFor()
  await context.setOffline(true)
  await page.close()
  const offline = await context.newPage()
  await offline.goto(origin + '/carnet')
  await offline.getByRole('button', { name: 'Ajouter', exact: true }).first().click()
  const dialog = offline.getByRole('dialog')
  await dialog.getByLabel('Matière ou intitulé du cours').fill('Sciences')
  await dialog.getByRole('textbox', { name: 'Contenu de la séance' }).fill('Le cycle de l’eau')
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await dialog.waitFor({ state: 'hidden' })
  await offline.reload()
  await offline.locator('[data-lesson-id]').first().click()
  assert.equal(await dialog.getByRole('textbox', { name: 'Contenu de la séance' }).textContent(), 'Le cycle de l’eau')
  const paths = await offline.evaluate(async () => {
    const cacheNames = await caches.keys()
    return (await Promise.all(cacheNames.map(async key => (await (await caches.open(key)).keys()).map(r => new URL(r.url).pathname)))).flat()
  })
  assert.ok(paths.includes('/carnet'))
  assert.ok(paths.every(path => path === '/carnet' || path.startsWith('/_nuxt/') || path.startsWith('/brand/')))
})

test('Échap rend le focus au cours et la grille distingue les classes d’une même matière', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 } })
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify(['5e A', '6e B'].map((group, i) => ({
      id: 'cours' + i, revision: 1, deleted: false, data: {
        kind: 'lesson', title: 'Mathématiques', group, start: new Date(new Date().setHours(i + 8, 0)).toISOString()
      }
    }))))
  })
  await page.goto(origin + '/carnet')
  const first = page.locator('[data-lesson-id="cours0"]')
  await first.press('Enter')
  await page.getByRole('dialog').waitFor()
  await page.keyboard.press('Escape')
  await page.getByRole('dialog').waitFor({ state: 'hidden' })
  assert.equal(await first.evaluate(el => document.activeElement === el), true)
  await page.keyboard.press('Tab')
  assert.equal(await page.evaluate(() => document.activeElement?.getAttribute('data-lesson-id')), 'cours1')
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  const week = page.getByRole('region', { name: 'Emploi du temps hebdomadaire' })
  await week.getByText('Mathématiques', { exact: true }).first().waitFor()
  await week.getByRole('button', { name: /Mathématiques 5e A/ }).waitFor()
})

test('la classe et la salle restent lisibles sur un créneau de 53 minutes en semaine', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ timezoneId: 'Europe/Paris' })
  await page.clock.setFixedTime(new Date('2026-12-08T08:00:00+01:00'))
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    localStorage.setItem('cafe-latte.agenda.hide-empty-weekends', 'true')
    localStorage.setItem('cafe-latte.local.v1', JSON.stringify([{
      id: 'maths', revision: 1, deleted: false, data: {
        kind: 'lesson', title: 'Mathématiques - 5e 1', group: '5e 1', location: 'Salle 204',
        start: '2026-12-08T14:06:00+01:00', end: '2026-12-08T14:59:00+01:00'
      }
    }]))
  })
  await page.goto(origin + '/carnet')
  await page.getByRole('button', { name: 'Semaine', exact: true }).click()
  const period = page.getByRole('button', { name: /Mathématiques 14:06 – 14:59 5e 1 Salle 204/ })
  await period.waitFor()
  await page.evaluate(() => document.fonts.ready)
  for (const width of [1680, 390]) {
    await page.setViewportSize({ width, height: 900 })
    const room = period.getByText('Salle 204', { exact: true })
    assert.ok(await room.evaluate(el => el.scrollWidth <= el.clientWidth && el.scrollHeight <= el.clientHeight))
    const bounds = (await period.boundingBox())!, label = (await room.boundingBox())!
    assert.ok(label.y + label.height <= bounds.y + bounds.height)
  }
})

test('un import iCal local écrit le lot une seule fois ou laisse le carnet intact', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.clock.setFixedTime(new Date('2026-09-10T10:00:00Z'))
  await page.addInitScript(() => {
    localStorage.setItem('cafe-latte.mode', 'local')
    const write = Storage.prototype.setItem
    Storage.prototype.setItem = function (key, value) {
      if (key === 'cafe-latte.local.v1') {
        if (sessionStorage.getItem('fail')) {
          throw new DOMException('Stockage saturé', 'QuotaExceededError')
        }
        sessionStorage.setItem('writes', String(Number(sessionStorage.getItem('writes')) + 1))
      }
      write.call(this, key, value)
    }
  })
  await page.goto(origin + '/carnet/pronote')
  await page.getByText('Importer un calendrier iCal').click()
  const upload = (location: string) => page.getByLabel('Fichier iCal').setInputFiles({
    name: 'cours.ics',
    mimeType: 'text/calendar',
    buffer: Buffer.from(['BEGIN:VCALENDAR', 'VERSION:2.0',
      ...Array.from({ length: 10 }, (_, index) => [
        'BEGIN:VEVENT', 'UID:cours-' + index, 'SUMMARY:Mathématiques', 'LOCATION:' + location,
        'DTSTART:2026091' + index + 'T080000Z', 'DTEND:2026091' + index + 'T085500Z', 'END:VEVENT'
      ]).flat(), 'END:VCALENDAR', ''].join('\r\n'))
  })
  const snapshot = () => page.evaluate(() => [localStorage.getItem('cafe-latte.local.v1'), sessionStorage.getItem('writes')])
  await upload('A')
  await page.getByText('10 événement(s) importé(s) ou actualisé(s).').waitFor()
  const original = await snapshot()
  assert.equal(original[1], '1')
  assert.equal(JSON.parse(original[0]!).length, 10)
  await upload('A')
  await page.getByText('0 événement(s) importé(s) ou actualisé(s).', { exact: true }).waitFor()
  assert.deepEqual(await snapshot(), original)
  await page.evaluate(() => sessionStorage.setItem('fail', '1'))
  await upload('B')
  await page.getByText(/Stockage saturé|espace de stockage|stockage du navigateur/i).waitFor()
  assert.deepEqual(await snapshot(), original)
})

test('calendrier sur téléphone, ajout depuis le carnet local et retour à la fiche', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 360, height: 740 } })
  await page.goto(origin + '/connexion?carnet=local')
  assert.equal(await page.locator('link[rel="manifest"]').getAttribute('href'), '/manifest.webmanifest')
  await page.getByRole('button', { name: 'Ouvrir le carnet local' }).click()
  await page.getByRole('button', { name: 'Ajouter', exact: true }).first().click()
  const dialog = page.getByRole('dialog')
  await dialog.getByLabel('Matière ou intitulé du cours').fill('Sciences')
  await dialog.getByText('Calendrier et rappel', { exact: true }).click()
  await choose(dialog, 'Rappel du calendrier', '15 minutes avant')
  const google = dialog.getByRole('link', { name: 'Google Agenda', exact: true })
  assert.equal(await google.count(), 0)
  const download = page.waitForEvent('download')
  await dialog.getByRole('button', { name: 'Enregistrer et ajouter au calendrier' }).click()
  const file = await download
  assert.match(file.suggestedFilename(), /\.ics$/)
  const calendar = (await readFile(await file.path(), 'utf8')).replace(/\r\n /g, '')
  assert.match(calendar, /SUMMARY:Sciences/)
  assert.match(calendar, /TRIGGER:-PT15M/)
  const url = calendar.match(/^URL:(.+)$/m)![1]!
  assert.ok(url.startsWith(origin + '/carnet?evenement='))
  await page.goto(url)
  await dialog.getByRole('button', { name: 'Ajouter à mon calendrier', exact: true }).waitFor()
  assert.equal(await dialog.getByLabel('Matière ou intitulé du cours').inputValue(), 'Sciences')
  const link = new URL((await google.getAttribute('href'))!)
  assert.equal(link.searchParams.get('text'), 'Sciences')
  assert.ok(link.searchParams.get('details')!.endsWith(url))
  assert.equal(await dialog.getByRole('link', { name: 'Outlook.com', exact: true }).count(), 1)
  await dialog.getByLabel('Matière ou intitulé du cours').fill('Physique')
  await google.waitFor({ state: 'detached' })
  await dialog.getByLabel('Matière ou intitulé du cours').fill('Sciences')
  await google.waitFor()
  await page.goto(origin + '/carnet/notes')
  await page.getByRole('button', { name: 'Tâche', exact: true }).click()
  await dialog.getByLabel('Titre', { exact: true }).fill('Corriger les copies')
  await dialog.getByRole('button', { name: 'Enregistrer', exact: true }).click()
  await page.getByRole('button', { name: 'Corriger les copies', exact: true }).click()
  await dialog.locator('input[type="datetime-local"]').fill('2027-01-19T10:00')
  await dialog.getByText('Calendrier et rappel', { exact: true }).click()
  const task = page.waitForEvent('download')
  await dialog.getByRole('button', { name: 'Enregistrer et ajouter au calendrier' }).click()
  assert.match(await readFile(await (await task).path(), 'utf8'), /SUMMARY:Corriger les copies/)
  await page.goto(origin + '/carnet/compte')
  await page.getByRole('heading', { name: 'Sauvegarde du carnet' }).waitFor()
  assert.equal(await page.getByRole('heading', { name: 'Abonnement au calendrier' }).count(), 0)
})

test('calendrier privé, connexion et retour à la fiche de la dernière page, création et révocation', async (t) => {
  const browser = await chromium.launch({ channel: 'chromium' })
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 320, height: 700 } })
  const email = await mockSignIn(page, 'free')
  const id = '384ae4c7-fba5-487d-b41b-4a32b81cff35'
  await page.route('**/api/items?after=*', (route) => {
    const more = route.request().url().endsWith('after=0')
    const data = { kind: 'meeting', title: 'Rentrée', start: '2027-09-01T10:00:00Z', end: '2027-09-01T12:00:00Z' }
    return route.fulfill({ json: { more, cursor: more ? 1 : 2, items: more ? [] : [{ id, revision: 1, data }] } })
  })
  let kinds: string[] = []
  await page.route('**/api/calendar', (route) => {
    const request = route.request()
    if (request.method() === 'PUT') {
      kinds = request.postDataJSON().kinds
    }
    else if (request.method() === 'DELETE') {
      kinds = []
    }
    return route.fulfill({ json: { kinds, id: kinds.length ? 'test' : null, path: kinds.length ? '/api/calendar.ics?key=test' : null } })
  })
  await page.goto(origin + '/carnet?evenement=' + id)
  await page.getByLabel('Adresse e-mail').fill(email)
  await page.getByRole('button', { name: 'Recevoir un code' }).click()
  await page.getByLabel('Code de connexion').fill('123456')
  await page.getByRole('button', { name: 'Vérifier le code' }).click()
  assert.equal(await page.getByRole('dialog').getByLabel('Titre', { exact: true }).inputValue(), 'Rentrée')
  await page.goto(origin + '/carnet/compte')
  await page.getByRole('checkbox', { name: 'Événements' }).check()
  await page.getByRole('button', { name: 'Créer un lien privé' }).click()
  const revoke = page.getByRole('button', { name: 'Révoquer le lien' })
  await revoke.waitFor()
  assert.deepEqual(kinds, ['lesson', 'meeting'])
  assert.ok(await page.locator('.calendar-subscription').evaluate(el => el.scrollWidth <= el.clientWidth))
  const copy = page.getByRole('button', { name: 'Copier le lien privé' })
  const subscribe = page.getByRole('link', { name: 'Apple et autres', exact: true })
  const google = page.getByRole('link', { name: 'Google Agenda', exact: true })
  const outlook = page.getByRole('link', { name: 'Outlook.com', exact: true })
  assert.equal(await subscribe.getAttribute('href'), origin.replace(/^https?:/, 'webcal:') + '/api/calendar.ics?key=test')
  assert.equal(new URL((await google.getAttribute('href'))!).searchParams.get('cid'), await subscribe.getAttribute('href'))
  assert.equal(new URL((await outlook.getAttribute('href'))!).searchParams.get('url'), origin + '/api/calendar.ics?key=test')
  assert.equal(await google.getAttribute('rel'), 'noopener noreferrer')
  await page.getByRole('checkbox', { name: 'Cours', exact: true }).uncheck()
  assert.equal(await copy.isDisabled(), true)
  assert.equal(await subscribe.count() + await google.count() + await outlook.count(), 0)
  await page.getByRole('button', { name: 'Enregistrer la sélection' }).click()
  await page.getByText('Sélection enregistrée. Le lien reste le même.').waitFor()
  assert.deepEqual(kinds, ['meeting'])
  await page.evaluate(() => Object.defineProperty(navigator, 'clipboard', { value: undefined }))
  await copy.click()
  assert.equal(await page.getByLabel('Lien privé', { exact: true }).inputValue(), origin + '/api/calendar.ics?key=test')
  await revoke.click()
  await page.getByRole('dialog').getByRole('button', { name: 'Annuler' }).click()
  await revoke.click()
  await page.getByRole('dialog').getByRole('button', { name: 'Révoquer le lien' }).click()
  await page.getByText('Lien révoqué.').waitFor()
  assert.deepEqual(kinds, [])
})
