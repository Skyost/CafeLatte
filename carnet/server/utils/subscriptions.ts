import type { H3Event } from 'h3'
import { database } from '#platform'
import type { PublicOffer } from '@cafe-latte/web/instance'

/** Whether this instance checks subscriptions before synchronizing edits. */
export function paidInstance(event: H3Event) {
  return instanceConfig(event).billing.mode === 'revenuecat'
}

/** Keep a secret or a sandbox checkout key out of the public checkout in production. */
export function billingReady(config: ReturnType<typeof instanceConfig>['billing']) {
  const sandbox = config.webKey.startsWith('rcb_sb_')
  return !!(config.projectId && config.secretKey && config.entitlement && /^rcb_[\w-]+$/.test(config.webKey)
    && (sandbox ? config.environment === 'sandbox' : config.environment === 'production'))
}

/** Display the instance's advertised price. The store confirms the localized price before charging. */
export function publicOffer(event: H3Event): PublicOffer {
  const config = instanceConfig(event).billing
  if (!paidInstance(event)) {
    return { mode: 'free', available: true, amount: null, period: null }
  }
  return {
    mode: 'revenuecat',
    available: billingReady(config),
    amount: config.displayPrice || null,
    period: config.displayPeriod || null,
    ...(config.annualPrice && { annualAmount: config.annualPrice })
  }
}

interface BillingRow {
  account_key: string
  valid_until: number
  checked: number
  cache_scope: string
}

/** Subscription fields returned by RevenueCat REST v2 for all three storefronts. */
interface StoreSubscription {
  gives_access: boolean
  environment: string
  entitlements: { items: { lookup_key: string }[] }
  management_url: string | null
}

/** Read each subscription page in the configured environment. Never follow a provider URL with credentials. */
async function providerStatus(config: ReturnType<typeof instanceConfig>['billing'], accountKey: string) {
  const path = '/v2/projects/' + encodeURIComponent(config.projectId) + '/customers/'
    + encodeURIComponent(accountKey) + '/subscriptions'
  const url = new URL(path, 'https://api.revenuecat.com')
  url.searchParams.set('environment', config.environment)
  url.searchParams.set('limit', '100')
  let active = false
  const seen = new Set<string>()
  for (;;) {
    const response = await fetch(url, {
      headers: { Authorization: 'Bearer ' + config.secretKey },
      redirect: 'manual',
      signal: AbortSignal.timeout(8000)
    }).catch(() => problem(503, 'Le service d’abonnement est momentanément injoignable.'))
    if (response.status === 404) {
      break // A new account has no store customer until the SDK opens.
    }
    if (!response.ok) {
      problem(503, 'La vérification de l’abonnement est temporairement indisponible.')
    }
    const page = await response.json() as { items: StoreSubscription[], next_page: string | null }
    for (const sub of page.items) {
      if (sub.environment !== config.environment || !sub.gives_access
        || !sub.entitlements.items.some(e => e.lookup_key === config.entitlement)) {
        continue
      }
      active = true
      if (sub.management_url && URL.canParse(sub.management_url) && new URL(sub.management_url).protocol === 'https:') {
        return { active, url: sub.management_url }
      }
    }
    if (!page.next_page) {
      break
    }
    const cursor = new URL(page.next_page, url).searchParams.get('starting_after')
    if (!cursor || seen.has(cursor)) {
      problem(502, 'La réponse du service d’abonnement est incomplète.')
    }
    seen.add(cursor)
    url.searchParams.set('starting_after', cursor)
  }
  return { active, url: null }
}

/** Resolve access for a verified account, creating a store identity only when billing applies. */
async function accountStatus(event: H3Event, email: string, force: boolean) {
  const config = instanceConfig(event).billing
  if (config.mode === 'revenuecat' && config.exemptEmails.includes(email)) {
    return { exempt: true as const, active: true, url: null }
  }
  if (config.mode !== 'revenuecat' || !billingReady(config)) {
    problem(503, 'La facturation reste à configurer sur ce serveur.')
  }
  const db = await database(event)
  const query = 'SELECT * FROM revenuecat_accounts WHERE email=?'
  let [row] = await db.rows<BillingRow>(query, email)
  if (!row) {
    await db.run('INSERT INTO revenuecat_accounts(email,account_key) VALUES(?,?) ON CONFLICT(email) DO NOTHING',
      email, crypto.randomUUID())
    row = (await db.rows<BillingRow>(query, email))[0]
  }
  if (!row) {
    throw new Error('Missing billing account')
  }
  const now = Date.now()
  const scope = JSON.stringify([config.projectId, config.entitlement, config.environment])
  if (!force && row.cache_scope === scope && now - row.checked < 300_000) {
    return { appUserId: row.account_key, active: row.valid_until > now, url: null }
  }
  const result = await providerStatus(config, row.account_key)
  await db.run('UPDATE revenuecat_accounts SET checked=?,valid_until=?,cache_scope=? WHERE email=? AND checked<=?',
    now, result.active ? now + 300_000 : 0, scope, email, now)
  return { appUserId: row.account_key, ...result }
}

/**
 * Entitlement lookup for the authenticated account. Free and exempt accounts return active access
 * with billing disabled. Set force after purchase to bypass the cached provider result.
 */
export async function subscription(event: H3Event, email: string, force = false) {
  if (!paidInstance(event)) {
    return { enabled: false, active: true }
  }
  const { appUserId, active, exempt } = await accountStatus(event, email, force)
  if (exempt) {
    return { enabled: false, active: true, exempt: true }
  }
  return { enabled: true, active, appUserId }
}

/** Reject paid-instance writes while preserving the client's offline edits. */
export async function requireSubscription(event: H3Event, email: string) {
  if (paidInstance(event) && !(await subscription(event, email)).active) {
    problem(402, 'La synchronisation nécessite un abonnement actif.')
  }
}

/** Authorize a purchase for the authenticated account after checking for an existing subscription. */
export async function checkoutAccount(event: H3Event, email: string) {
  await limit(event, 'billing:' + email, 20, 600000)
  const { appUserId, active, exempt } = await accountStatus(event, email, true)
  if (exempt) {
    problem(409, 'Accès offert par ce serveur.')
  }
  if (active) {
    problem(409, 'Votre abonnement est déjà actif.')
  }
  return { appUserId, webKey: instanceConfig(event).billing.webKey }
}

/** Open management at the store where the customer bought the subscription. */
export async function subscriptionPortal(event: H3Event, email: string) {
  await limit(event, 'billing-portal:' + email, 20, 600000)
  const { url, exempt } = await accountStatus(event, email, true)
  if (exempt) {
    problem(409, 'Accès offert par ce serveur.')
  }
  if (!url) {
    problem(404, 'Gérez votre abonnement depuis le service utilisé pour l’achat.')
  }
  return { url }
}
