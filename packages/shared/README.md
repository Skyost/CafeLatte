# Ressources communes

Le carnet et la vitrine lisent ici les éléments qui doivent rester identiques. Le paquet ne contient que des données : chaque application les affiche avec son propre code.

| Élément | Fichiers de référence |
| --- | --- |
| Couleurs claires et sombres, aussi utilisées pour les PDF, et fonds de l’écran de classe | [palette.ts](palette.ts) |
| Zones de vacances scolaires et territoires des jours fériés | [calendar.ts](calendar.ts) |
| Tasse, logo et logo pour fond sombre | [icon.svg](assets/brand/icon.svg), [logo.svg](assets/brand/logo.svg) et [logo-reversed.svg](assets/brand/logo-reversed.svg) |

Les applications importent ces fichiers par le paquet pnpm `@cafe-latte/shared`. Après une modification de [palette.ts](palette.ts), `pnpm generate:shared` met à jour les [variables SCSS](../web/app/assets/styles/_palette.scss) du [socle web](../web/README.md). `pnpm test` vérifie qu’elles sont à jour.

Pour modifier la marque, changez `icon.svg` ou `logo.svg`, puis lancez `node dev/scripts/brand-assets.ts`. Le script recrée le logo pour fond sombre, les favicons, l’image de partage et les icônes du carnet installé. Terminez par les [vérifications du dépôt](../../README.md#vérifier-une-modification).

## Note sur l’utilisation des agents de code

Ce projet a été créé par un humain (moi, [Hugo Delaunay](https://forge.apps.education.fr/hdelaunay)) à l’aide d’agents de code. Malgré cette utilisation de l’IA, cela ne veut pas dire que ce projet est du _slop_ : les lignes sont vérifiées, revues et parfois même écrites à la main !
