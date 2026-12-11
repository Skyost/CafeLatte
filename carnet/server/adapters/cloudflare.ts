import type { SmtpSender } from '../email/message'
import { WorkerMailer, LogLevel } from 'worker-mailer'

export { clientAddress, database } from './d1'
export { fileStore } from './r2'

/** Send through an implicit-TLS SMTP relay, with encryption established before authentication. */
export function smtpSender(connectionUrl: string): SmtpSender | undefined {
  const url = URL.parse(connectionUrl)
  if (url?.protocol !== 'smtps:' || !url.hostname || url.port === '25' || url.search) {
    return
  }
  return message => WorkerMailer.send({
    host: url.hostname,
    port: Number(url.port || 465),
    secure: true,
    logLevel: LogLevel.NONE,
    authType: ['plain', 'login'],
    credentials: url.username ? { username: decodeURIComponent(url.username), password: decodeURIComponent(url.password) } : undefined
  }, message)
}
