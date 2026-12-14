# Ressources communes

Le carnet, la vitrine et le compagnon mobile lisent ici les éléments qui doivent rester identiques sur le web et sur le téléphone. Le paquet ne contient que des données : chaque client les affiche avec son propre code.

| Élément | Fichiers de référence |
| --- | --- |
| Couleurs claires et sombres, aussi utilisées pour les PDF, et fonds de l’écran de classe | [palette.ts](palette.ts) |
| Zones de vacances scolaires et territoires des jours fériés | [calendar.ts](calendar.ts) |
| Tasse, logo et logo pour fond sombre | [icon.svg](assets/brand/icon.svg), [logo.svg](assets/brand/logo.svg) et [logo-reversed.svg](assets/brand/logo-reversed.svg) |
| Cas de test communs au web et au mobile : export PDF, sauvegarde du carnet et bornes des vacances | [fixtures](fixtures/) |

Le web importe ces fichiers par le paquet pnpm `@cafe-latte/shared`. Flutter ne lit pas le TypeScript : `pnpm generate:shared`, à la racine, produit les fichiers dont le compagnon a besoin, ainsi que les variables SCSS du [socle web](../web/README.md).

| Source | Fichiers générés |
| --- | --- |
| [palette.ts](palette.ts) | [palette.g.dart](../../mobile/lib/design/theme/palette.g.dart) et [_palette.scss](../web/app/assets/styles/_palette.scss) |
| [calendar.ts](calendar.ts) | [calendar.dart](lib/calendar.dart), importé par le compagnon sous `package:cafe_latte_shared/calendar.dart` |
| [logo.svg](assets/brand/logo.svg) et [logo-reversed.svg](assets/brand/logo-reversed.svg) | Logos compilés du compagnon dans [mobile/assets/brand](../../mobile/assets/brand/) |

Les fichiers générés sont versionnés pour que le compagnon puisse se construire avec Flutter seul. `pnpm test` vérifie qu’ils sont à jour. Seule la recompilation d’un logo demande Dart, après `flutter pub get` dans `mobile`. L’export PDF du compagnon lit directement le SVG d’origine du logo, déclaré dans [pubspec.yaml](pubspec.yaml).

Pour modifier la marque, changez `icon.svg` ou `logo.svg`, puis lancez `node dev/scripts/brand-assets.ts`. Le script recrée le logo pour fond sombre, les favicons, l’image de partage et les icônes Android et iOS, puis lance `pnpm generate:shared`. Terminez par les [vérifications du dépôt](../../README.md#vérifier-une-modification).

## Note sur l’utilisation des agents de code

Ce projet a été créé par un humain (moi, [Hugo Delaunay](https://forge.apps.education.fr/hdelaunay)) à l’aide d’agents de code. Malgré cette utilisation de l’IA, cela ne veut pas dire que ce projet est du _slop_ : les lignes sont vérifiées, revues et parfois même écrites à la main !
