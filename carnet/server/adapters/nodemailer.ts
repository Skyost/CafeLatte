import nodemailer from 'nodemailer'
import type { SmtpSender } from '../email/message'

/** Create a Nodemailer sender for a configured SMTP or SMTPS relay. */
export function smtpSender(connectionUrl: string): SmtpSender | undefined {
  const url = URL.parse(connectionUrl)
  if (!url || !['smtps:', 'smtp:'].includes(url.protocol) || !url.hostname) {
    return
  }
  return async (message) => {
    const transport = nodemailer.createTransport(connectionUrl)
    try {
      await transport.sendMail(message)
    }
    finally {
      transport.close()
    }
  }
}
