/**
 * Print the login-code template as JSON for installation on SimpleMailer. The code and
 * duration remain placeholders until the relay renders a message.
 */
import { loginCodeTemplate } from '../server/email/login-code-template.ts'

// SimpleMailer substitutes the two validated values on its PHP host.
const { subject, html, text: txt } = loginCodeTemplate('{{ code }}', '{{ minutes }} min')
process.stdout.write(JSON.stringify({ subject, html, txt }, null, 2) + '\n')
