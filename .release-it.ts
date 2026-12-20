import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { archive, forge, packageName, packageUrl, projectId, stable, tagPrefix } from './carnet/setup.mts'
import manifest from './package.json' with { type: 'json' }

const project = 'hdelaunay/cafe-latte'
const preview = process.argv.includes('--dry-run')
const retry = process.argv.includes('--no-increment')
// The last notebook tag predates the removal of the native companion.
const commits = { ignore: /^\w+\(mobile\)!?:/ }
const bundle = 'carnet/dist/' + archive
const setup = 'carnet/setup.mts'
const tagName = tagPrefix + '${version}'
// Keep the last notebook release as the baseline until the first shared tag exists.
const previousTag = (manifest.version === '0.3.0' ? 'carnet-v' : tagPrefix) + manifest.version

interface NotesContext {
  'version': string
  'latestTag': string | null
  'changelog': string
  'repo': { host: string, repository: string }
  'dry-run': boolean
}

/** Resume an interrupted upload only from the tagged commit, with its original bundle and notes. */
async function retryNotes(version: string, dryRun: boolean) {
  const tag = tagPrefix + version
  const head = execFileSync('git', ['tag', '--points-at', 'HEAD', '--list', tag], { encoding: 'utf8' }).trim()
  if (head !== tag) {
    throw new Error(`La reprise doit être lancée sur le commit de ${tag}.`)
  }
  if (!dryRun) {
    const marker = execFileSync('tar', ['-xOzf', bundle, 'server/VERSION'], { encoding: 'utf8' }).trim()
    if (marker !== version) {
      throw new Error(`L’archive locale ne correspond pas à ${tag}.`)
    }
    const response = await fetch(`${forge}/api/v4/projects/${projectId}/releases/${tag}`)
    if (response.status !== 404) {
      throw new Error(`Impossible de confirmer l’absence de ${tag} sur La Forge (HTTP ${response.status}).`)
    }
  }
  const entry = readFileSync('CHANGELOG.md', 'utf8').split(/^## /m, 2)[1]
  if (!entry?.startsWith(`[${version}](`)) {
    throw new Error(`La dernière entrée de CHANGELOG.md doit correspondre à ${tag}.`)
  }
  return '## ' + entry
}

/** Keep digests in the release itself so the installer can verify the registry download. */
async function releaseNotes({ version, latestTag, changelog, repo, 'dry-run': dryRun }: NotesContext) {
  if (!dryRun && (repo.host !== new URL(forge).host || repo.repository !== project)) {
    throw new Error('Publiez Café Latte depuis le dépôt de La Forge.')
  }
  if (!stable.test(version)) {
    throw new Error('Le programme d’installation attend une version stable au format X.Y.Z.')
  }
  if (latestTag !== previousTag) {
    throw new Error(`Le tag ${previousTag} est introuvable dans l’historique de cette branche. Vérifiez les tags de La Forge.`)
  }
  const projectUrl = `${forge}/${project}/-`
  const source = `${projectUrl}/blob/${tagPrefix}${version}`
  const installer = `curl -fsSL ${packageUrl(version, 'setup.mts')} | node --input-type=module-typescript -`
  const notes = retry ? await retryNotes(version, dryRun) : changelog
  const changes = notes.replace(/^#{1,2} .*?(?:\r?\n|$)/, '').trim()
  const sha256 = (path: string) => createHash('sha256').update(readFileSync(path)).digest('hex')
  const hashes = dryRun
    ? 'Empreintes calculées après la compilation.'
    : `${sha256(bundle)}  ${archive}\n${sha256(setup)}  setup.mts`
  return `Cette version de Café Latte réunit le carnet et la vitrine. Vous pouvez installer le carnet seul. Son archive contient l’interface web et le serveur de synchronisation.

## Installer le carnet en une commande

Sur un serveur Linux avec Node.js, curl et tar, remplacez l’adresse d’exemple par celle de votre carnet. La commande crée le dossier \`cafe-latte/\` avec sa base SQLite et son secret. Ajoutez \`--service\` pour que le carnet démarre automatiquement en service systemd. Le [guide d’auto-hébergement](${source}/carnet/AUTO-HEBERGEMENT.md) détaille la configuration, le démarrage et les sauvegardes.

\`\`\`sh
${installer} https://carnet.exemple.fr --version ${version}
\`\`\`

Pour mettre à jour une installation par archive, sauvegardez vos données puis lancez la commande suivante depuis le dossier parent. Si le carnet a été installé avec \`--service\`, le script l’arrête et le relance lui-même. Sinon, arrêtez-le avant et redémarrez-le après.

\`\`\`sh
${installer} --upgrade --version ${version}
\`\`\`

## Publier la vitrine (facultatif)

Récupérez les [sources de Café Latte ${tagPrefix}${version}](${projectUrl}/tree/${tagPrefix}${version}) et lancez \`pnpm install --frozen-lockfile\` à la racine. [Configurez les adresses de la vitrine](${source}/vitrine/README.md#relier-la-vitrine-à-un-carnet), puis lancez \`pnpm build:vitrine\`. Publiez le contenu de \`vitrine/.output/public/\` sur votre hébergement statique.

## SHA-256

Pour vérifier le script avant de l’exécuter, téléchargez \`setup.mts\` et comparez le résultat de \`sha256sum setup.mts\` à son empreinte. Le script vérifie lui-même l’archive.

\`\`\`text
${hashes}
\`\`\`

## Changements

<details>
<summary>Voir les changements de la version ${version}</summary>

${changes || 'Mise à jour de maintenance.'}

</details>

[Toutes les versions de Café Latte](${source}/CHANGELOG.md)`
}

export default {
  git: {
    requireBranch: 'main',
    requireCommits: !retry,
    commit: !retry,
    tag: !retry,
    push: !retry,
    changelog: false,
    requireCleanWorkingDir: !preview,
    commitMessage: 'chore: Publication de la version ${version}.',
    tagMatch: previousTag,
    tagName,
    tagAnnotation: 'Café Latte v${version}',
    pushArgs: ['--atomic', '--follow-tags']
  },
  npm: { publish: false },
  hooks: retry
    ? {}
    : {
        'after:bump': 'pnpm run release:check'
      },
  gitlab: {
    release: true,
    releaseName: 'Café Latte v${version}',
    origin: forge,
    repoId: projectId,
    skipChecks: preview,
    useGenericPackageRepositoryForAssets: true,
    genericPackageRepositoryName: packageName,
    assets: [bundle, setup],
    releaseNotes
  },
  plugins: retry
    ? {}
    : {
        '@release-it/conventional-changelog': {
          infile: 'CHANGELOG.md',
          header: '# Versions de Café Latte',
          commitsOpts: commits,
          gitRawCommitsOpts: commits,
          context: { commit: '-/commit', issue: '-/issues', compare: '-/compare' },
          preset: {
            name: 'conventionalcommits',
            types: [
              { type: 'feat', section: 'Nouveautés' },
              { type: 'fix', section: 'Corrections' },
              { type: 'refactor', section: 'Évolutions' },
              { type: 'perf', section: 'Performances' },
              { type: 'style', section: 'Interface' },
              { type: 'revert', section: 'Retours en arrière' }
            ]
          }
        }
      }
}
