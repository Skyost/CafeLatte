/**
 * Generate the shared artwork and notebook manifest from the full logo.
 * Only --images requires rsvg-convert and ImageMagick, keeping checks portable.
 */
import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { logo, shareImage, tagline, touchIcon } from '../brand.ts'
import { artwork, palette } from '../palette.ts'
import { root, save } from './output.ts'

const shared = 'packages/shared/assets'
const web = 'packages/web/public'
const { light } = palette
const paper = artwork.paper.toUpperCase()
const signature = readFileSync(join(root, shared, logo.light), 'utf8')

// The cup is drawn once, in its own coordinate system before the wordmark transform.
const cup = signature.match(/<g id="tasse">.*?<\/g>/s)?.[0]
// Invert only the wordmark ink, even if the UI palette changes independently of the SVG.
const ink = signature.match(/<g id="nom" fill="(#[\da-f]{6})"/i)?.[1]
if (!cup || !ink || !cup.includes(`fill="${ink}"`)) {
  throw new Error('Expected the cup and wordmark to share their ink in ' + logo.light)
}
const icon = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="12 23 364 364" role="img" aria-labelledby="titre description">
  <title id="titre">Café Latte</title>
  <desc id="description">Une tasse couleur café dont la mousse dessine les pages d’un livre ouvert.</desc>
  ${cup}
</svg>
`

// The browser tab can be dark independently of the website.
const favicon = icon.replace(cup, `<style>
    @media (prefers-color-scheme: dark) { path[fill="${ink}"] { fill: ${paper}; } }
  </style>
  ${cup}`)
save(web + '/favicon.svg', favicon)
save(shared + logo.icon, icon)
save(shared + logo.dark, signature.replaceAll(ink, paper))

const icons = [192, 512].map(size => ({ size, src: `/icon-${size}.png` }))
const manifest = {
  id: '/carnet',
  name: 'Café Latte',
  short_name: 'Café Latte',
  description: 'Agenda et carnet de bord des enseignants',
  lang: 'fr',
  start_url: '/carnet',
  scope: '/',
  display: 'standalone',
  background_color: light.paper,
  theme_color: light.espresso,
  icons: icons.flatMap(({ src, size }) => {
    const icon = { src, sizes: `${size}x${size}`, type: 'image/png' }
    return size === 512 ? [icon, { ...icon, purpose: 'maskable' }] : [icon]
  })
}
save('carnet/public/manifest.webmanifest', JSON.stringify(manifest, null, 2) + '\n')

/** Render an SVG at the requested pixel width without an intermediate file. */
function png(svg: string, width: number, path: string) {
  save(path, execFileSync('rsvg-convert', ['--width', String(width)], { input: svg }))
}

/** Embed the vector artwork in the larger SVG without external resource references. */
function image(svg: string, x: number, y: number, width: number, height: number) {
  const data = Buffer.from(svg).toString('base64')
  return `<image x="${x}" y="${y}" width="${width}" height="${height}" xlink:href="data:image/svg+xml;base64,${data}"/>`
}

/** Create a standalone SVG with the target image's aspect ratio. */
function canvas(width: number, height: number, content: string) {
  return `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${width}" height="${height}">${content}</svg>`
}

if (process.argv.includes('--images')) {
  const tabIcon = web + '/icon-32.png'
  png(icon, 32, tabIcon)
  save(web + '/favicon.ico', execFileSync('magick', [
    join(root, tabIcon), '-define', 'icon:auto-resize=32,16', 'ico:-'
  ]))

  const square = canvas(512, 512,
    `<rect width="512" height="512" fill="${paper}"/>` + image(icon, 52, 52, 408, 408))
  png(square, touchIcon.size, web + touchIcon.src)
  for (const { size, src } of icons) {
    png(square, size, 'carnet/public' + src)
  }

  // A notebook margin and ruled edges frame the logo outside the central crop.
  const { width, height } = shareImage
  const caption = tagline.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')
  const share = canvas(width, height, `
  <defs><pattern id="rules" width="${width}" height="40" patternUnits="userSpaceOnUse">
    <path d="M0 .5H${width}" fill="none" stroke="${artwork.rule}"/>
  </pattern></defs>
  <rect width="${width}" height="${height}" fill="${paper}"/>
  <path d="M0 0H${width}V116H0ZM0 518H${width}V${height}H0Z" fill="url(#rules)"/>
  <path d="M70 0V${height}M77 0V${height}" fill="none" stroke="${light.caramel}" stroke-width="2"/>
  ${image(signature, 222, 172, 780, 191.7)}
  <text x="612" y="412" fill="${light.roast}" text-anchor="middle" font-family="DejaVu Sans, sans-serif" font-size="34">${caption}.</text>
`)
  png(share, width, web + shareImage.src)
}
