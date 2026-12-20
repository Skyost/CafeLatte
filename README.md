<h1>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="packages/shared/assets/brand/logo-reversed.svg">
    <img src="packages/shared/assets/brand/logo.svg" alt="Café Latte" width="300">
  </picture>
</h1>

**Les cours au clair, le café encore chaud.**

[Café Latte](https://cafe-latte.fr) est un carnet de bord pour les enseignants. Dans l’agenda, chaque séance réunit le contenu du cours, les devoirs, les documents et les choses à prévoir. Vous pouvez imprimer la journée ou la semaine en PDF, projeter un écran de classe et garder vos pense-bêtes à portée de main.

Le carnet s’utilise dans un navigateur. Avec un compte, vous retrouvez vos fiches sur vos appareils. Si votre établissement le permet, vous pouvez aussi importer votre emploi du temps et synchroniser le cahier de textes avec l’Espace Professeurs PRONOTE.

<a href="screenshot.webp"><img src="screenshot.webp" width="960" alt="Agenda du 14 au 18 septembre. À droite de l’emploi du temps, le pense-bête, la prochaine séance et deux préparatifs pour vendredi."></a>

## Héberger son carnet

Pour un enseignant ou un établissement, **le carnet suffit**. Il contient l’interface web, les comptes et la synchronisation. Le carnet s’ouvre aussi sur téléphone et permet de [suivre ses cours dans un calendrier externe](carnet/README.md#ajouter-des-événements-à-son-calendrier). La vitrine est facultative et sert à présenter une instance au public.

Lisez le [guide d’auto-hébergement du carnet](carnet/AUTO-HEBERGEMENT.md) pour plus d’informations.

## Essayer en local

Depuis la racine du dépôt, utilisez les versions de Node et de pnpm indiquées dans le [package.json](package.json).

```sh
pnpm install --frozen-lockfile
pnpm dev
```

Ouvrez le [carnet local](http://localhost:3000/connexion?carnet=local) pour essayer l’agenda sans compte. Pour tester la synchronisation, [inscrivez-vous](http://localhost:3000/inscription) avec une adresse e-mail. En développement, le code à six chiffres apparaît par défaut dans le terminal.

## Repères dans le dépôt

| Projet | Ce que vous y trouverez |
| --- | --- |
| [Carnet](carnet/README.md) | Agenda, liaison PRONOTE et sauvegardes. Application Nuxt et API Nitro. |
| [Vitrine](vitrine/README.md) | Accueil, tarifs et FAQ. Site statique généré par Nuxt. |
| [Socle web](packages/web/README.md) | Composants Vue, styles et navigation partagés par les deux applications web. |
| [Ressources communes](packages/shared/README.md) | Palette, logos et zones scolaires partagés par les applications web. |

## Vérifier une modification

Depuis la racine, `pnpm lint` et `pnpm typecheck` vérifient le code web. Lancez ensuite `pnpm build` puis `pnpm test` pour tester le carnet et les pages HTML générées. Les versions des bibliothèques partagées sont dans le [catalogue pnpm](pnpm-workspace.yaml).

Après avoir modifié la [palette](packages/shared/palette.ts), lancez `pnpm generate:shared`. Pour régénérer aussi les images après une modification du logo ou du slogan, lancez `pnpm generate:brand`. Les [ressources communes](packages/shared/README.md) détaillent les outils nécessaires.

Pour les parcours navigateur, installez Chromium avec `pnpm --dir carnet exec playwright-core install chromium`, laissez `pnpm dev` ouvert et lancez `pnpm test:navigation` dans un autre terminal.

## Publier une version sur La Forge

Le carnet et la vitrine partagent le numéro du [package.json](package.json), un tag `vX.Y.Z` et un [historique des changements](CHANGELOG.md). Chaque [version de Café Latte](https://forge.apps.education.fr/hdelaunay/cafe-latte/-/releases) fournit l’archive du carnet pour Node et SQLite, son [installateur](carnet/setup.mts) et les sources de la [vitrine à configurer](vitrine/README.md#relier-la-vitrine-à-un-carnet). Les deux sites se déploient séparément.

Depuis la racine, sur `main`, deux commandes permettent de préparer la publication sans jeton ni modification de version.

| Commande | Résultat |
| --- | --- |
| `pnpm run release:preview` | Affiche le numéro proposé et les notes tirées des commits depuis le dernier tag de publication. |
| `pnpm run release:check` | Produit `carnet/dist/cafe-latte-carnet.tar.gz`, génère la vitrine et lance les tests des deux applications. |

Pour publier, synchronisez `main` avec La Forge et vérifiez que le dépôt est propre. Gardez les configurations du dépôt génériques. Git doit pouvoir pousser la branche et le tag. Fournissez à `GITLAB_TOKEN` un jeton GitLab de portée `api` autorisé à publier sur le projet.

Lancez **`pnpm run release`** ou `pnpm run release X.Y.Z` pour choisir un numéro stable. [release-it](.release-it.ts) met à jour la version, relance les vérifications et complète le journal. Après confirmation, il pousse le commit et le tag, envoie l’archive et le script au registre GitLab et publie leurs empreintes SHA-256 dans les notes.

Si l’envoi échoue après le push, vérifiez que la publication est absente de La Forge. Restez sur le commit du tag et conservez l’archive dans `carnet/dist/`. La commande `pnpm run release --no-increment` reprend l’envoi sans nouveau commit ni nouveau tag.

## Note sur l’utilisation des agents de code

Ce projet a été créé par un humain (moi, [Hugo Delaunay](https://forge.apps.education.fr/hdelaunay)) à l’aide d’agents de code. Malgré cette utilisation de l’IA, cela ne veut pas dire que ce projet est du _slop_ : les lignes sont vérifiées, revues et parfois même écrites à la main !

## Licence

Café Latte est publié sous [licence MIT](LICENSE). Son connecteur PRONOTE utilise [Pawnote LTS](https://github.com/BlocksHub/Pawnote-LTS), dont la [licence GPL-3.0-or-later](patches/pawnote-lts/LICENSE.md) s’applique aux distributions qui l’embarquent.

PRONOTE est une marque déposée d’Index Éducation. Café Latte est un projet indépendant, sans affiliation avec Index Éducation.
