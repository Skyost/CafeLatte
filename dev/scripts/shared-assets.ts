/**
 * Regenerate the SCSS palette from the shared colors without loading Nuxt. Pass --check to detect
 * drift without updating the tracked file.
 */
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { board, moduleTints, palette } from '../../packages/shared/palette.ts'

const root = new URL('../../', import.meta.url)
const check = process.argv.includes('--check')

const kebab = (key: string) => key.replace(/[A-Z]/g, letter => '-' + letter.toLowerCase())

/** Check one color and write it as a CSS custom property. */
function color(key: string, value: string) {
  if (!/^#[0-9a-f]{6}$/.test(value)) {
    throw Error('Expected a hexadecimal color for ' + key)
  }
  return `  --${kebab(key)}: ${value.replace(/^#(.)\1(.)\2(.)\3$/, '#$1$2$3')};`
}

const scss: string[] = []
for (const [theme, colors] of Object.entries(palette)) {
  scss.push(`@mixin ${theme} {\n${Object.entries(colors).map(([key, value]) => color(key, value)).join('\n')}\n}`)
}
scss.push(`@mixin board {\n${Object.entries(board).map(([key, value]) => color('board-' + key, value)).join('\n')}\n}`)
type Tint = (typeof moduleTints)[number]['surface']
/** Write a module tint as a CSS value that follows the current theme. */
const cssTint = (tint: Tint) => typeof tint === 'string'
  ? `var(--${kebab(tint)})`
  : `color-mix(in srgb, var(--${kebab(tint.mix)}) ${tint.amount}%, var(--${kebab(tint.base)}))`
scss.push(`@mixin module-tints {\n${moduleTints.map(({ types, surface, label }) =>
  `  ${types.map(type => '.module-' + type).join(',\n  ')} {\n    --module-surface: ${cssTint(surface)};\n    --module-label: ${cssTint(label)};\n  }`).join('\n\n')}\n}`)

const path = 'packages/web/app/assets/styles/_palette.scss'
const file = new URL(path, root)
const content = `// Generated from packages/shared/palette.ts by pnpm generate:shared.\n\n${scss.join('\n\n')}\n`
if (!existsSync(file) || readFileSync(file, 'utf8') !== content) {
  if (check) {
    throw Error(path + ' is out of date. Run pnpm generate:shared.')
  }
  writeFileSync(file, content)
}
