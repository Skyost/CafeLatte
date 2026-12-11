import { accountEmail } from './email/address.ts'
import { loginCodeParams, renderLoginCode } from './email/message.ts'

/** Environment supplied by Node or by the current Worker's request. Bindings can also be objects. */
export type InstanceEnvironment = Record<string, unknown>

const mailDrivers = ['auto', 'smtp', 'resend', 'cloudflare', 'simplemailer-free', 'simplemailer-template', 'dev-console'] as const
const billingModes = ['free', 'revenuecat'] as const
let warnedAboutSentryDsn = false

/** Resolve exact addresses from a TypeScript list or a comma-separated environment setting. */
function readEmailList(name: string, value: unknown): string[] {
  if (value === undefined || (typeof value === 'string' && !value.trim())) {
    return []
  }
  const entries: unknown = typeof value === 'string' ? value.split(',') : value
  if (!Array.isArray(entries)) {
    throw new Error(`Format invalide pour ${name}. Séparez les adresses par des virgules.`)
  }
  return [...new Set(entries.map((entry) => {
    const email = accountEmail(entry)
    if (!email || email.includes('*')) {
      throw new Error(`Adresse invalide dans ${name}. Indiquez des adresses e-mail complètes.`)
    }
    return email
  }))]
}

/** Read the environment for this invocation, including runtime-only Worker secrets. */
function defaults(env: InstanceEnvironment, allowedEmails?: string[], exemptEmails?: string[]) {
  function read(name: string) {
    const value = env['CAFELATTE_' + name]
    return typeof value === 'string' ? value : ''
  }

  const annualReset = read('ANNUAL_RESET').trim().toLowerCase()
  if (annualReset && !['true', 'false'].includes(annualReset)) {
    throw new Error('CAFELATTE_ANNUAL_RESET doit valoir true ou false.')
  }

  return {
    /** External HTTP(S) URL used for sign-in cookies, billing returns and link previews. */
    url: read('PUBLIC_ORIGIN'),
    /** Optional public website linked from the notebook. Resolved at build time. */
    siteOrigin: read('SITE_ORIGIN'),
    /** Public Sentry project DSN shared by the browser and the server. Empty disables error reporting. */
    sentryDsn: read('SENTRY_DSN'),
    /** Persistent signing and encryption secret. Keep the same value when migrating an instance. */
    secret: read('SECRET'),
    /** Managed anti-bot check before issuing email codes. Configure both keys to enable it. */
    turnstile: {
      /** Public site key registered for this notebook's hostname. */
      siteKey: read('TURNSTILE_SITE_KEY'),
      /** Private Siteverify credential. Never expose it to clients. */
      secretKey: read('TURNSTILE_SECRET_KEY')
    },
    /** Account access rules shared by the web notebook and mobile companion. */
    access: {
      /** Exact email addresses allowed to sign in and synchronize. An empty list opens registration. */
      allowedEmails: readEmailList('CAFELATTE_ALLOWED_EMAILS', allowedEmails ?? env.CAFELATTE_ALLOWED_EMAILS)
    },
    /** Location of the SQLite file, relative to the working directory or absolute. Used on Node. */
    sqlitePath: read('SQLITE_PATH') || '.data/cafe-latte.sqlite',
    /** Reverse proxies in front of Node that append the client address to X-Forwarded-For. 0 trusts none. */
    trustedProxies: Number(read('TRUSTED_PROXIES') || 0),
    /** Public identity shown in the terms of use and privacy policy. */
    operator: {
      /** Person or organisation operating this instance. */
      name: read('INSTANCE_OPERATOR'),
      /** Public contact email address or HTTPS page. */
      contact: read('INSTANCE_CONTACT')
    },
    /** Display names of the hosting providers, selected according to the running platform. */
    hosting: {
      /** Hosting provider displayed on a Worker. */
      cloudflare: read('HOSTING_CLOUDFLARE') || 'Cloudflare',
      /** Hosting provider displayed on a Node or Docker installation. */
      node: read('HOSTING_NODE')
    },
    /** Public name of the SMTP provider, which cannot be inferred from the transport. */
    smtpProvider: read('SMTP_PROVIDER'),
    /** Additional public disclosures about the operator's infrastructure. */
    privacy: {
      /** Processors, processing locations and any applicable transfer safeguards. */
      providers: read('INSTANCE_PRIVACY_PROVIDERS'),
      /** Actual retention periods for infrastructure logs, backups and billing records. */
      infrastructureRetention: read('INSTANCE_PRIVACY_RETENTION')
    },
    /** Clear the previous school year's dated entries on August 30. */
    annualReset: annualReset !== 'false',
    /** Five-field schedule shared by Nitro and the Cloudflare Cron Trigger, set at build time. */
    cleanupCron: read('CLEANUP_CRON') || '0 * * * *',
    /** Lifetimes enforced by the server and published by the public instance endpoint. */
    durations: {
      /** Minutes before a single-use email code expires. */
      loginCodeMinutes: Number(read('LOGIN_CODE_MINUTES') || 10),
      /** Minutes in the email and IP request-counting window. */
      loginRequestWindowMinutes: Number(read('LOGIN_REQUEST_WINDOW_MINUTES') || 15),
      /** Hours before a standard browser sign-in expires. */
      webSessionHours: Number(read('WEB_SESSION_HOURS') || 8),
      /** Days before an explicitly remembered browser sign-in expires. Zero disables the option. */
      rememberedWebSessionDays: Number(read('REMEMBERED_WEB_SESSION_DAYS') || 30),
      /** Days before a mobile bearer token expires. */
      mobileSessionDays: Number(read('MOBILE_SESSION_DAYS') || 30),
      /** Minutes allowed to complete a PRONOTE PIN challenge. */
      teacherPinMinutes: Number(read('TEACHER_PIN_MINUTES') || 5),
      /** Minimum age of an unreferenced lesson attachment before removal, in hours. */
      unusedFileHours: Number(read('UNUSED_FILE_HOURS') || 24)
    },
    /** Transport used to send sign-in codes. */
    email: {
      /** Explicit transport, or automatic selection from the configured credentials and bindings. */
      driver: (read('MAIL_DRIVER') || 'auto') as (typeof mailDrivers)[number],
      /** Sender address for SMTP, Resend and Cloudflare. SimpleMailer sets its own sender. */
      from: read('MAIL_FROM'),
      /** SMTP connection URL including optional percent-encoded credentials. */
      smtpUrl: read('SMTP_URL'),
      /** API key for the Resend transactional email service. */
      resendApiKey: read('RESEND_API_KEY'),
      /** Base URL of the SimpleMailer installation containing send.php. */
      simpleMailerUrl: read('SIMPLEMAILER_URL'),
      /** API key accepted by that SimpleMailer installation. */
      simpleMailerApiKey: read('SIMPLEMAILER_API_KEY'),
      /** Public name of the service operating the SimpleMailer relay. */
      simpleMailerProvider: read('SIMPLEMAILER_PROVIDER'),
      /** Build the subject and plain or rich body for locally rendered messages. */
      render: renderLoginCode,
      /** Map a sign-in code to the parameters configured on the SimpleMailer server. */
      templateParams: loginCodeParams
    },
    /** Optional recurring subscription on hosted instances. */
    billing: {
      /** Free access or a RevenueCat subscription. */
      mode: (read('BILLING_MODE') || 'free') as (typeof billingModes)[number],
      /** Verified accounts granted synchronization by this instance without a store subscription. */
      exemptEmails: readEmailList('CAFELATTE_BILLING_EXEMPT_EMAILS', exemptEmails ?? env.CAFELATTE_BILLING_EXEMPT_EMAILS),
      /** RevenueCat project, server-only v2 key and shared entitlement lookup key. */
      projectId: read('REVENUECAT_PROJECT_ID'),
      secretKey: read('REVENUECAT_SECRET_KEY'),
      entitlement: read('REVENUECAT_ENTITLEMENT') || 'carnet',
      /** Public Web Billing SDK key for the selected store environment. */
      webKey: read('REVENUECAT_WEB_KEY'),
      environment: read('REVENUECAT_ENVIRONMENT') || 'production',
      /** Optional indicative price on the public website, before opening the store. */
      displayPrice: read('BILLING_DISPLAY_PRICE'),
      displayPeriod: read('BILLING_DISPLAY_PERIOD'),
      /** Advertise annual web checkout only when the operator has configured its package and price. */
      annualPrice: read('BILLING_ANNUAL_PRICE').trim()
    },
    /** Provider access and school defaults used by the teacher connection form. */
    pronote: {
      /** Additional trusted PRONOTE hostnames, separated by commas. */
      hosts: read('PRONOTE_HOSTS'),
      /** JSON object mapping additional ENT display names to HTTPS entry points. */
      entPortals: read('PRONOTE_ENT_PORTALS'),
      /** School portal initially suggested to teachers. */
      defaultPortal: read('PRONOTE_DEFAULT_PORTAL')
    },
    /** Timetable import and scheduled refresh settings. */
    calendar: {
      /** IANA timezone for school times supplied without an offset. */
      timezone: read('CALENDAR_TIMEZONE') || 'Europe/Paris',
      /** Dedicated bearer secret for invoking the calendar maintenance endpoint. */
      cronSecret: read('CALENDAR_CRON_SECRET'),
      /** Minimum delay between two scheduled refreshes of the same calendar, in minutes. */
      refreshMinutes: Number(read('CALENDAR_REFRESH_MINUTES') || 60),
      /** Optional five-field cron expression which refreshes due calendars from a Nitro task. Empty disables it. */
      refreshCron: read('CALENDAR_REFRESH_CRON')
    }
  }
}

/** Effective instance settings. Only explicitly selected fields may be returned by public endpoints. */
export type InstanceConfig = ReturnType<typeof defaults>
type Overrides = { [K in keyof InstanceConfig]?: InstanceConfig[K] extends object ? Partial<InstanceConfig[K]> : InstanceConfig[K] }

/**
 * Create the instance configuration loader used at build time and per request.
 * The returned function reads the supplied environment, or the process
 * environment by default. Explicit TypeScript settings take precedence over
 * environment defaults, including empty access and billing exemption lists.
 *
 * @throws When the loader encounters invalid durations, driver names, scheduling
 * or access settings. An invalid optional diagnostics DSN disables reporting.
 */
export function defineCafeLatteConfig({ access, billing, ...overrides }: Overrides) {
  const { exemptEmails, ...billingOverrides } = billing ?? {}
  return (env: InstanceEnvironment = process.env): InstanceConfig => {
    const base = defaults(env, access?.allowedEmails, exemptEmails)
    const config = {
      ...base,
      ...overrides,
      turnstile: { ...base.turnstile, ...overrides.turnstile },
      operator: {
        ...base.operator,
        ...overrides.operator
      },
      hosting: {
        ...base.hosting,
        ...overrides.hosting
      },
      privacy: {
        ...base.privacy,
        ...overrides.privacy
      },
      durations: {
        ...base.durations,
        ...overrides.durations
      },
      email: {
        ...base.email,
        ...overrides.email
      },
      billing: {
        ...base.billing,
        ...billingOverrides
      },
      calendar: {
        ...base.calendar,
        ...overrides.calendar
      },
      pronote: {
        ...base.pronote,
        ...overrides.pronote
      }
    }
    config.sentryDsn = config.sentryDsn.trim()
    if (config.sentryDsn) {
      const url = URL.canParse(config.sentryDsn) ? new URL(config.sentryDsn) : undefined
      if (!url || !['https:', 'http:'].includes(url.protocol) || !/^\w+$/.test(url.username)
        || url.password || url.search || url.hash || !/\/\d+$/.test(url.pathname)) {
        config.sentryDsn = ''
        if (!warnedAboutSentryDsn) {
          warnedAboutSentryDsn = true
          console.warn('CAFELATTE_SENTRY_DSN invalide. Les rapports sont désactivés. Utilisez un DSN public avec un numéro de projet.')
        }
      }
    }
    if (typeof config.annualReset !== 'boolean') {
      throw new Error('CAFELATTE_ANNUAL_RESET doit valoir true ou false.')
    }
    if (!mailDrivers.includes(config.email.driver)) {
      throw new Error('Valeur invalide pour CAFELATTE_MAIL_DRIVER.')
    }
    if (!billingModes.includes(config.billing.mode)) {
      throw new Error('Valeur invalide pour CAFELATTE_BILLING_MODE.')
    }
    for (const [name, value] of Object.entries(config.durations)) {
      if (name === 'rememberedWebSessionDays' && value === 0) {
        continue
      }
      if (!Number.isSafeInteger(value) || value < 1 || !Number.isSafeInteger(Date.now() + value * 86_400_000)) {
        throw new Error(`Durée invalide dans cafe-latte.config.ts : ${name}. Indiquez un entier positif.`)
      }
    }
    if (!Number.isSafeInteger(config.trustedProxies) || config.trustedProxies < 0 || config.trustedProxies > 10) {
      throw new Error('Le réglage trustedProxies doit être un entier entre 0 et 10.')
    }
    if (config.cleanupCron.trim().split(/\s+/).length !== 5) {
      throw new Error('Le réglage cleanupCron doit être une expression cron à cinq champs.')
    }
    if (config.calendar.refreshCron && config.calendar.refreshCron.trim().split(/\s+/).length !== 5) {
      throw new Error('Le réglage calendar.refreshCron doit être une expression cron à cinq champs.')
    }
    return config
  }
}
