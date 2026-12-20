import { palette } from '@cafe-latte/shared/palette'
import { escapeText } from 'entities'
import type { EmailContent } from './message.ts'

/** Compose the sign-in email with either real values or SimpleMailer placeholders. */
export function loginCodeTemplate(code: string, lifetime: string): Required<EmailContent> {
  const { light } = palette
  const title = 'Votre code de connexion'
  const instruction = 'Saisissez ce code dans Café Latte pour ouvrir votre carnet.'
  const validity = `Valable ${lifetime}`
  const usage = 'Usage unique'
  const unsolicited = 'Si vous n’avez pas demandé ce code, vous pouvez ignorer ce message.'

  return {
    subject: 'Votre code Café Latte',
    text: [title, instruction, code, `${validity} · ${usage}`, unsolicited].join('\n\n'),
    html: `<!doctype html>
<html lang="fr">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="color-scheme" content="light dark">
  <title>${title} · Café Latte</title>
  <style>
    @media (max-width: 480px) {
      .frame { padding: 20px 10px !important; }
      .inset { padding-left: 20px !important; padding-right: 20px !important; }
      .title { font-size: 30px !important; }
    }
    @media (prefers-color-scheme: dark) {
      .paper { background-color: #251c18 !important; }
      .sheet { background-color: #322721 !important; border-color: #675447 !important; }
      .ink { color: #fff6eb !important; }
      .muted { color: #e0cdbb !important; }
      .slip { background-color: #44342a !important; }
      .foot { border-color: #675447 !important; }
    }
  </style>
</head>
<body class="paper" style="margin:0;padding:0;background-color:${light.paper};">
  <table role="presentation" class="paper" width="100%" cellspacing="0" cellpadding="0" border="0" bgcolor="${light.paper}">
    <tr><td class="frame" align="center" style="padding:40px 16px;">
      <!--[if mso]><table role="presentation" width="520" cellspacing="0" cellpadding="0" border="0"><tr><td><![endif]-->
      <table role="presentation" class="sheet" width="100%" cellspacing="0" cellpadding="0" border="0" bgcolor="${light.page}"
        style="max-width:520px;border:1px solid ${light.line};border-radius:12px;background-color:${light.page};text-align:left;font-family:Arial,Helvetica,sans-serif;">
        <tr>
          <td class="inset" bgcolor="${light.chrome}" style="padding:18px 32px;border-radius:11px 11px 0 0;border-bottom:3px solid ${light.caramel};">
            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0">
              <tr>
                <td style="font: bold 22px/1.2 Georgia,serif;color:#fff6eb;">Café Latte</td>
                <td align="right" style="font: 13px/1.4 Arial,Helvetica,sans-serif;color:${light.onChromeMuted};">Carnet professeur</td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td class="inset" style="padding:28px 32px 26px;">
            <h1 class="title ink" style="margin:0 0 10px;font:normal 34px/1.14 Georgia,serif;letter-spacing:-0.6px;text-wrap:balance;color:${light.espresso};">${title}</h1>
            <p class="muted" style="margin:0 0 20px;font-size:16px;line-height:1.5;color:${light.muted};">${instruction}</p>
            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0">
              <tr>
                <td class="slip" bgcolor="${light.foam}" style="padding:16px 18px;border-left:3px solid ${light.caramel};border-radius:0 6px 6px 0;">
                  <p class="ink" dir="ltr" style="margin:0 0 4px;font:bold 36px/1.2 'Courier New',monospace;letter-spacing:4px;white-space:nowrap;color:${light.espresso};">${escapeText(code)}</p>
                  <p class="muted" style="margin:0;font-size:14px;line-height:1.5;color:${light.muted};">${escapeText(validity)} · <span style="white-space:nowrap;">${usage}</span></p>
                </td>
              </tr>
            </table>
          </td>
        </tr>
        <tr>
          <td class="inset muted foot" style="padding:16px 32px 18px;border-top:1px solid ${light.line};font-size:14px;line-height:1.5;color:${light.muted};">${unsolicited}</td>
        </tr>
      </table>
      <!--[if mso]></td></tr></table><![endif]-->
    </td></tr>
  </table>
</body>
</html>`
  }
}
