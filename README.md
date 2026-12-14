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

Pour un enseignant ou un établissement, **le carnet suffit**. Il contient l’interface web, les comptes et la synchronisation. Le compagnon mobile peut se connecter à votre serveur. La vitrine est facultative et sert à présenter une instance au public. [Guide d’auto-hébergement du carnet](carnet/AUTO-HEBERGEMENT.md)

Sur un serveur Linux avec [Node.js](package.json), `curl` et `tar`, remplacez l’adresse d’exemple et lancez cette commande depuis le dossier parent de l’installation.

```sh
curl -fsSL https://forge.apps.education.fr/hdelaunay/cafe-latte/-/raw/main/carnet/setup.mts | node --input-type=module-typescript - https://carnet.exemple.fr
```

Le script installe la dernière [version stable du carnet](https://forge.apps.education.fr/hdelaunay/cafe-latte/-/releases) dans `cafe-latte/`. [Configurez la messagerie](carnet/AUTO-HEBERGEMENT.md#configurer-la-messagerie) puis [démarrez le serveur](carnet/AUTO-HEBERGEMENT.md#archive-node). Pour une instance existante, suivez la [procédure de mise à jour](carnet/AUTO-HEBERGEMENT.md#sauvegarder-et-mettre-à-jour).

## Essayer en local

Depuis la racine du dépôt, utilisez les versions de Node et de pnpm indiquées dans le [package.json](package.json).

```sh
pnpm install --frozen-lockfile
pnpm dev
```

Ouvrez le carnet local pour essayer l’agenda sans compte. Pour tester la synchronisation, inscrivez-vous avec une adresse e-mail. En développement, le code à six chiffres apparaît par défaut dans le terminal. [Ouvrir le carnet local](http://localhost:3000/connexion?carnet=local) · [Tester l’inscription](http://localhost:3000/inscription)

## Repères dans le dépôt

| Projet | Ce que vous y trouverez |
| --- | --- |
| [Carnet](carnet/README.md) | Agenda, liaison PRONOTE et sauvegardes. Application Nuxt et API Nitro. |
| [Compagnon mobile](mobile/README.md) | Carnet hors ligne et rappels sur Android et iOS. Application Flutter. |
| [Vitrine](vitrine/README.md) | Accueil, tarifs et FAQ. Site statique généré par Nuxt. |
| [Socle web](packages/web/README.md) | Composants Vue, styles et navigation partagés par les deux applications web. |
| [Ressources communes](packages/shared/README.md) | Palette, logos, zones scolaires et jeux de données de test du web et du mobile. |

## Vérifier une modification

Depuis la racine, `pnpm lint` et `pnpm typecheck` vérifient le code web. Lancez ensuite `pnpm build` puis `pnpm test` pour tester le carnet et les pages HTML générées. Les versions des bibliothèques partagées sont dans le [catalogue pnpm](pnpm-workspace.yaml).

Après avoir modifié la [palette](packages/shared/palette.ts), le [catalogue des zones et territoires](packages/shared/calendar.ts) ou les [logos](packages/shared/assets/brand/), lancez `pnpm generate:shared`. Les fichiers SCSS et Dart et les logos compilés pour Flutter sont versionnés pour que le compagnon puisse se construire avec Flutter seul. `pnpm test` vérifie qu’ils sont à jour.

Pour les parcours navigateur, installez Chromium avec `pnpm --dir carnet exec playwright-core install chromium`, laissez `pnpm dev` ouvert et lancez `pnpm test:navigation` dans un autre terminal. Le compagnon a ses propres [commandes de vérification](mobile/README.md#lancer-en-développement).

## Note sur l’utilisation des agents de code

Ce projet a été créé par un humain (moi, [Hugo Delaunay](https://forge.apps.education.fr/hdelaunay)) à l’aide d’agents de code. Malgré cette utilisation de l’IA, cela ne veut pas dire que ce projet est du _slop_ : les lignes sont vérifiées, revues et parfois même écrites à la main !

## Licence

Café Latte est publié sous [licence MIT](LICENSE). Son connecteur PRONOTE utilise [Pawnote LTS](https://github.com/BlocksHub/Pawnote-LTS), dont la [licence GPL-3.0-or-later](patches/Pawnote-LICENSE.md) s’applique aux distributions qui l’embarquent.

PRONOTE est une marque déposée d’Index Éducation. Café Latte est un projet indépendant, sans affiliation avec Index Éducation.
