/**
 * Build web icons, social previews and native launcher artwork from the shared brand SVGs.
 * Run after editing the source art to update the platform assets together.
 */
// Regenerate the platform assets from the two approved SVGs with node dev/scripts/brand-assets.ts.
// Requires rsvg-convert and ImageMagick. Pass --mobile to also rebuild native assets.
import { execFileSync } from 'node:child_process'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../../', import.meta.url))
const brand = 'packages/shared/assets/brand'
const webBrand = 'packages/web/public/brand'
const android = 'mobile/android/app/src/main/res'
const ios = 'mobile/ios/Runner/Assets.xcassets'
const paper = '#F6EFE6'
const icon = readFileSync(join(root, brand, 'icon.svg'), 'utf8')
const signature = readFileSync(join(root, brand, 'logo.svg'), 'utf8')
const inverse = signature.replaceAll('#2B1D16', '#F6EFE6')
const paths = [...icon.matchAll(/<path fill="([^"]+)" d="([^"]+)"\s*\/>/g)]
if (paths.length !== 4) {
  throw Error('Vérifiez les tracés de la tasse avant de générer les icônes natives.')
}

function save(path: string, value: string | Buffer) {
  const out = join(root, path)
  mkdirSync(dirname(out), { recursive: true })
  writeFileSync(out, value)
}

function png(svg: string, width: number, path: string) {
  save(path, execFileSync('rsvg-convert', ['--width', String(width)], { input: svg }))
}

function image(svg: string, x: number, y: number, width: number, height: number) {
  const data = Buffer.from(svg).toString('base64')
  return `<image x="${x}" y="${y}" width="${width}" height="${height}" xlink:href="data:image/svg+xml;base64,${data}"/>`
}

function canvas(width: number, height: number, content: string) {
  return `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${width}" height="${height}">${content}</svg>`
}

// The browser tab can be dark independently of the website.
const favicon = icon.replace('  <g id="tasse">', `  <style>
    @media (prefers-color-scheme: dark) { path[fill="#2B1D16"] { fill: #F6EFE6; } }
  </style>
  <g id="tasse">`)
save('packages/web/public/favicon.svg', favicon)
save(brand + '/logo-reversed.svg', inverse)
const mobile = process.argv.includes('--mobile')
execFileSync('node', [join(root, 'dev/scripts/shared-assets.ts'), ...(mobile ? ['--mobile'] : [])], { stdio: 'inherit' })
const tabIcon = 'packages/web/public/icon-32.png'
png(icon, 32, tabIcon)
execFileSync('magick', [
  join(root, tabIcon), '-define', 'icon:auto-resize=32,16', join(root, 'packages/web/public/favicon.ico')
])

const appIcon = (corner: number) => canvas(512, 512,
  `<rect width="512" height="512" rx="${corner}" fill="${paper}"/>` + image(icon, 52, 52, 408, 408))
const square = appIcon(0)
png(square, 180, webBrand + '/apple-touch-icon.png')
for (const size of [192, 512]) {
  png(square, size, 'carnet/public/icon-' + size + '.png')
}

// A notebook margin and ruled edges frame the logo outside the central crop.
const share = canvas(1200, 630, `
  <defs><pattern id="rules" width="1200" height="40" patternUnits="userSpaceOnUse">
    <path d="M0 .5H1200" fill="none" stroke="#E8DCCD"/>
  </pattern></defs>
  <rect width="1200" height="630" fill="${paper}"/>
  <path d="M0 0H1200V116H0ZM0 518H1200V630H0Z" fill="url(#rules)"/>
  <path d="M70 0V630M77 0V630" fill="none" stroke="#C59248" stroke-width="2"/>
  ${image(signature, 222, 172, 780, 191.7)}
  <text x="612" y="412" fill="#64483A" text-anchor="middle" font-family="DejaVu Sans, sans-serif" font-size="34">Les cours au clair, le café encore chaud.</text>
`)
png(share, 1200, webBrand + '/share.png')

if (!mobile) {
  process.exit(0)
}
const catalog: {
  images: {
    size: string
    scale: string
    filename: string
  }[]
}
  = JSON.parse(readFileSync(join(root, ios, 'AppIcon.appiconset/Contents.json'), 'utf8'))
for (const { size, scale, filename } of catalog.images) {
  png(square, parseFloat(size) * parseFloat(scale), ios + '/AppIcon.appiconset/' + filename)
}
for (const scale of [1, 2, 3]) {
  png(icon, 120 * scale, ios + '/LaunchImage.imageset/LaunchImage' + (scale === 1 ? '' : '@' + scale + 'x') + '.png')
}
for (const [density, size] of Object.entries({
  mdpi: 48,
  hdpi: 72,
  xhdpi: 96,
  xxhdpi: 144,
  xxxhdpi: 192
})) {
  png(appIcon(110), size, android + '/mipmap-' + density + '/ic_launcher.png')
}

const vector = (size: number, content: string) => `<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="${size}dp" android:height="${size}dp"
    android:viewportWidth="364" android:viewportHeight="364">
    <group android:translateX="-12" android:translateY="-23">
${content}
    </group>
</vector>
`
const shapes = paths.map(([, color, path]) =>
  `        <path android:fillColor="${color}" android:pathData="${path}"/>`)
save(android + '/drawable/cafe_latte.xml', vector(120, shapes.join('\n')))
// System notifications and themed launchers use alpha only. Cut the book out of the silhouette.
const stencil = `        <clip-path android:fillType="evenOdd" android:pathData="M12 23h364v364H12Z${paths[3][2]}"/>`
save(android + '/drawable/ic_reminder.xml', vector(24, [stencil, ...shapes.slice(0, 3)].join('\n')))
