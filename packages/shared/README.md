# Ressources communes

Le carnet et la vitrine importent leurs ressources communes depuis `@cafe-latte/shared`. Les [générateurs TypeScript](scripts/) s’exécutent avec Node, indépendamment de Nuxt.

| Élément | Fichiers de référence |
| --- | --- |
| Couleurs claires et sombres, aussi utilisées pour les PDF, et fonds de l’écran de classe | [palette.ts](palette.ts) |
| Zones de vacances scolaires et territoires des jours fériés | [calendar.ts](calendar.ts) |
| Slogan, chemins et dimensions des images | [brand.ts](brand.ts) |
| Logo et dessin de la tasse | [logo.svg](assets/brand/logo.svg), dont le groupe `tasse` sert aussi aux icônes |

## Régénérer les ressources

Depuis la racine du dépôt, modifiez les fichiers de référence puis lancez la commande adaptée.

| Commande | Usage |
| --- | --- |
| `pnpm generate:shared` | Met à jour les [variables SCSS](../web/app/assets/styles/_palette.scss), le manifeste du carnet, la tasse, le logo inversé et le favicon SVG. |
| `pnpm generate:brand` | Après un changement du logo, du slogan ou des couleurs des images, régénère les visuels, y compris les icônes PNG et ICO et l’image de partage. Nécessite `rsvg-convert` et ImageMagick (`magick`). |
| `pnpm check:shared` | Vérifie les fichiers texte générés sans les modifier. Ce contrôle est inclus dans `pnpm test` et ne nécessite aucun outil graphique. |

## Note sur l’utilisation des agents de code

Ce projet a été créé par un humain (moi, [Hugo Delaunay](https://forge.apps.education.fr/hdelaunay)) à l’aide d’agents de code. Malgré cette utilisation de l’IA, cela ne veut pas dire que ce projet est du _slop_ : les lignes sont vérifiées, revues et parfois même écrites à la main !
