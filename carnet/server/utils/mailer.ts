import type { H3Event } from 'h3'
import { smtpSender } from '#platform'
import { createCodeMailer } from '../email/mailer'

/** Use the same configured transport for public sign-in availability and actual challenge delivery. */
export function codeMailer(event: H3Event) {
  const config = instanceConfig(event)
  const bindings = event.context.cloudflare?.env
  return createCodeMailer(config, smtpSender(config.email.smtpUrl), bindings?.EMAIL, import.meta.dev, bindings?.SIMPLEMAILER)
}
