import { durationLabel } from '@cafe-latte/base/instance'
import { loginCodeTemplate } from './login-code-template.ts'

/** Data available to both locally rendered and provider-hosted sign-in templates. */
export interface LoginCode {
  /** Address requesting the sign-in code. */
  to: string
  /** Six digits, including any leading zeroes. */
  code: string
  /** Actual lifetime of the challenge stored in the database, in minutes. */
  minutes: number
}

/** Message content accepted by all transports that render the template locally. */
export interface EmailContent {
  /** Subject shown in the recipient's inbox. */
  subject: string
  /** Plain-text body, including the code and its lifetime. */
  text: string
  /** Rich alternative for mail clients that display HTML. */
  html?: string
}

/** Render the default French sign-in message. */
export function renderLoginCode({ code, minutes }: LoginCode): EmailContent {
  return loginCodeTemplate(code, durationLabel(minutes, 'minute'))
}

/** Parameters expected by the default SimpleMailer template contract. */
export function loginCodeParams({ code, minutes }: LoginCode): Record<string, string | number> {
  return { code, minutes }
}

/** A platform SMTP adapter is bound to its connection settings before the first send. */
export type SmtpSender = (message: EmailContent & { from: string, to: string }) => Promise<void>
