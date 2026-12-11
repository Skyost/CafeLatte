import type { InstanceConfig } from '../config.ts'
import type { EmailContent, LoginCode, SmtpSender } from './message.ts'

/** Transport and public provider information derived from the same readiness check. */
export interface CodeMailer {
  /** Provider name published in the privacy policy when known. */
  provider: string | null
  /** Resolve after acceptance by the mail service. Reject if the challenge must be discarded. */
  send(code: LoginCode): Promise<void>
}

/** Cloudflare Email Service's structured message binding. */
export interface EmailBinding {
  /** Submit one rendered email through the Worker's bound sending domain. */
  send(message: EmailContent & { from: string, to: string }): Promise<unknown>
}

/** Submit one provider request without redirecting its credentials or retrying an ambiguous delivery. */
async function post(url: string, headers: Record<string, string>, body: unknown, transport: Pick<typeof globalThis, 'fetch'> = globalThis) {
  const response = await transport.fetch(url, {
    method: 'POST',
    redirect: 'manual',
    signal: AbortSignal.timeout(10000),
    headers: {
      ...headers,
      'Content-Type': 'application/json'
    },
    body: JSON.stringify(body)
  })
  if (!response.ok) {
    throw new Error('Mail service unavailable')
  }
  return response
}

/** Resolve auto mode consistently for the server and the local development launcher. */
export function mailDriver(mail: InstanceConfig['email'], hasBinding: boolean, localConsole: boolean) {
  if (mail.driver !== 'auto') {
    return mail.driver
  }
  if (mail.resendApiKey) {
    return 'resend'
  }
  if (hasBinding) {
    return 'cloudflare'
  }
  if (localConsole && !mail.smtpUrl) {
    return 'dev-console'
  }
  return 'smtp'
}

/** Select one configured delivery path. An explicitly chosen unavailable driver disables email sign-in. */
export function createCodeMailer(
  config: InstanceConfig,
  smtp: SmtpSender | undefined,
  binding?: EmailBinding,
  localConsole = false,
  simpleMailer?: Pick<typeof globalThis, 'fetch'>
): CodeMailer | undefined {
  const mail = config.email
  const driver = mailDriver(mail, Boolean(binding), localConsole)
  const from = mail.from
  switch (driver) {
    case 'simplemailer-free':
    case 'simplemailer-template': {
      if (!mail.simpleMailerUrl || !mail.simpleMailerApiKey) {
        return
      }
      const endpoint = URL.parse(mail.simpleMailerUrl)
      if (!endpoint || !['http:', 'https:'].includes(endpoint.protocol) || endpoint.username || endpoint.password
        || endpoint.search || endpoint.hash) {
        return
      }
      endpoint.pathname = endpoint.pathname.replace(/\/+$/, '') + '/send.php'
      return {
        provider: mail.simpleMailerProvider || null,
        async send(code) {
          const body = driver === 'simplemailer-template'
            ? { to: code.to, locale: 'fr', params: mail.templateParams(code) }
            : { to: code.to, ...mail.render(code) }
          const response = await post(endpoint.href, { 'X-Api-Key': mail.simpleMailerApiKey }, body, simpleMailer)
          if ((await response.json()).ok !== true) {
            throw new Error('Mail service rejected message')
          }
        }
      }
    }
    case 'smtp':
      if (from && smtp) {
        return {
          provider: config.smtpProvider || null,
          send: code => smtp({ ...mail.render(code), from, to: code.to })
        }
      }
      return
    case 'cloudflare':
      if (from && binding) {
        return {
          provider: 'Cloudflare Email Service',
          async send(code) { await binding.send({ ...mail.render(code), from, to: code.to }) }
        }
      }
      return
    case 'resend':
      if (from && mail.resendApiKey) {
        return {
          provider: 'Resend',
          async send(code) {
            await post('https://api.resend.com/emails', { Authorization: 'Bearer ' + mail.resendApiKey },
              { ...mail.render(code), from, to: [code.to] })
          }
        }
      }
      return
    case 'dev-console':
      if (localConsole) {
        return {
          provider: null,
          async send(code) { console.info(`[Courriel local] ${code.to} — ${mail.render(code).text}`) }
        }
      }
  }
}
