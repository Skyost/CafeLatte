/**
 * Regenerate shared palette and calendar outputs for SCSS and Dart, and check compiled
 * brand assets. Pass --check to detect drift without updating tracked outputs.
 */
// Build the platform-specific files from the shared sources without loading Nuxt or Flutter.
// Only recompiling a changed logo requires the Flutter companion's Dart dependencies.
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { holidayZones, publicHolidayTerritories } from '../../packages/shared/calendar.ts'
import { board, moduleTints, palette } from '../../packages/shared/palette.ts'

const root = new URL('../../', import.meta.url)
const check = process.argv.includes('--check')

/** Verify or update one tracked output, leaving identical files untouched. */
function output(path: string, source: string, body: string) {
  const file = new URL(path, root)
  const content = `// Generated from packages/shared/${source} by pnpm generate:shared.\n\n${body}\n`
  if (existsSync(file) && readFileSync(file, 'utf8') === content) {
    return
  }
  if (check) {
    throw Error(path + ' is out of date. Run pnpm generate:shared.')
  }
  writeFileSync(file, content)
}

/** Quote a literal without allowing Dart interpolation in labels. */
function dartString(value: string) {
  return `'${value.replace(/[\\'$]/g, character => '\\' + character)}'`
}

/** Check one color and give its CSS custom property name, its CSS value and its Dart value. */
function color(key: string, value: string) {
  if (!/^#[0-9a-f]{6}$/.test(value)) {
    throw Error('Expected a hexadecimal color for ' + key)
  }
  return {
    css: `  --${key.replace(/[A-Z]/g, letter => '-' + letter.toLowerCase())}: ${value.replace(/^#(.)\1(.)\2(.)\3$/, '#$1$2$3')};`,
    dart: `Color(0xff${value.slice(1)})`
  }
}

const scss: string[] = []
const dart = ['part of \'app_theme.dart\';']
for (const [theme, colors] of Object.entries(palette)) {
  const properties: string[] = []
  const dartProperties = [`  brightness: Brightness.${theme},`]
  for (const [key, value] of Object.entries(colors)) {
    const { css, dart: dartValue } = color(key, value)
    properties.push(css)
    dartProperties.push(`  ${key}: ${dartValue},`)
  }
  scss.push(`@mixin ${theme} {\n${properties.join('\n')}\n}`)
  dart.push(`const _${theme}Palette = LattePalette._(\n${dartProperties.join('\n')}\n);`)
}
const boardColors = Object.entries(board).map(([key, value]) => ({ key: 'board' + key[0]!.toUpperCase() + key.slice(1), value }))
scss.push(`@mixin board {\n${boardColors.map(({ key, value }) => color(key, value).css).join('\n')}\n}`)
for (const { key, value } of boardColors) {
  dart.push(`/// Class screen color that stays the same whatever the theme.\nconst ${key} = ${color(key, value).dart};`)
}
type Tint = (typeof moduleTints)[number]['surface']
const kebab = (key: string) => key.replace(/[A-Z]/g, letter => '-' + letter.toLowerCase())
const dartColor = (key: string) => key.startsWith('board') ? key : 'palette.' + key
/** Write a module tint as a CSS value that follows the current theme. */
const cssTint = (tint: Tint) => typeof tint === 'string'
  ? `var(--${kebab(tint)})`
  : `color-mix(in srgb, var(--${kebab(tint.mix)}) ${tint.amount}%, var(--${kebab(tint.base)}))`
/** Write a module tint as a Dart expression reading the given palette. */
const dartTint = (tint: Tint) => typeof tint === 'string'
  ? dartColor(tint)
  : `Color.lerp(${dartColor(tint.base)}, ${dartColor(tint.mix)}, ${tint.amount / 100})!`
scss.push(`@mixin module-tints {\n${moduleTints.map(({ types, surface, label }) =>
  `  ${types.map(type => '.module-' + type).join(',\n  ')} {\n    --module-surface: ${cssTint(surface)};\n    --module-label: ${cssTint(label)};\n  }`).join('\n\n')}\n}`)
dart.push(`/// Surface of a class screen module of [type], blended from [palette] as on the web.
Color moduleSurface(Object? type, LattePalette palette) => switch (type) {
${moduleTints.map(({ types, surface }) => `  ${types.map(dartString).join(' || ')} => ${dartTint(surface)},`).join('\n')}
  _ => palette.page,
};`)
output('packages/web/app/assets/styles/_palette.scss', 'palette.ts', scss.join('\n\n'))
// The suspended companion is regenerated explicitly when native work resumes.
if (!process.argv.includes('--mobile')) {
  process.exit(0)
}
output('mobile/lib/design/theme/palette.g.dart', 'palette.ts', dart.join('\n\n'))

const zones = holidayZones.map(zone => '  ' + dartString(zone) + ',')
const territories = Object.entries(publicHolidayTerritories).map(([key, label]) => `  ${dartString(key)}: ${dartString(label)},`)
output('packages/shared/lib/calendar.dart', 'calendar.ts', [
  '/// School zones in the wording of the official dataset.',
  'const holidayZones = <String>[', ...zones, '];', '',
  '/// Territory identifiers and labels of the French public holiday calendar.',
  'const publicHolidayTerritories = <String, String>{', ...territories, '};'
].join('\n'))

// Flutter displays precompiled vector graphics. A manifest of fingerprints lets the check run without Dart.
const brand = 'packages/shared/assets/brand/'
const compiled = 'mobile/assets/brand/'
const manifestPath = compiled + 'sources.g.json'
const fingerprint = (path: string) => existsSync(new URL(path, root))
  ? createHash('sha256').update(readFileSync(new URL(path, root))).digest('hex')
  : null
const logos = ['logo', 'logo-reversed']
const recorded = existsSync(new URL(manifestPath, root))
  ? JSON.parse(readFileSync(new URL(manifestPath, root), 'utf8')) as Record<string, { svg: string, vec: string }>
  : {}
const manifest: Record<string, { svg: string, vec: string }> = {}
for (const name of logos) {
  const svg = fingerprint(brand + name + '.svg')!
  if (recorded[name]?.svg !== svg || recorded[name]?.vec !== fingerprint(compiled + name + '.vec')) {
    if (check) {
      throw Error(compiled + name + '.vec is out of date. Run pnpm generate:shared.')
    }
    execFileSync('dart', ['run', 'vector_graphics_compiler',
      '--input', fileURLToPath(new URL(brand + name + '.svg', root)),
      '--output', fileURLToPath(new URL(compiled + name + '.vec', root))
    ], { cwd: fileURLToPath(new URL('mobile', root)), stdio: 'inherit' })
  }
  manifest[name] = { svg, vec: fingerprint(compiled + name + '.vec')! }
}
const manifestContent = JSON.stringify(manifest, null, 2) + '\n'
if (!check && JSON.stringify(recorded, null, 2) + '\n' !== manifestContent) {
  writeFileSync(new URL(manifestPath, root), manifestContent)
}
