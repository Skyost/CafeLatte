# Visuels des stores

Cet outil génère les visuels des fiches Google Play et App Store à partir de l’application elle-même : six captures pour téléphone, quatre pour tablette, la bannière et l’icône de Google Play, ainsi que les mêmes captures aux formats iPhone et iPad. Il remplit un carnet de démonstration, ouvre chaque écran dans un test de widgets, puis place la capture dans un cadre d’appareil avec une légende, aux couleurs et dans les polices de l’application.

Depuis `mobile/`, après `flutter pub get` :

```sh
tool/screenshots/generate.sh
```

La génération prend une vingtaine de secondes et n’a besoin ni d’émulateur ni d’écran. Pour ne refaire qu’une partie, filtrez les tests par nom : `--name phone`, `--name tablet`, `--name iphone`, `--name ipad`, `--name "feature graphic"`, `--name icon` ou `--name "phone 3_board"`.

## Fichiers produits

```text
tool/screenshots/outputs/
  raw/phone/1_day.png          Écran brut de l’application, 1170 × 2532
  raw/tablet/1_week.png        Écran brut sur tablette, 2560 × 1600
  store/phone/1_day.png        Capture de la fiche, 1080 × 1920
  store/tablet/1_week.png      Capture tablette, 2560 × 1440
  store/iphone/1_day.png       Capture iPhone 6,9 pouces, 1290 × 2796
  store/ipad/1_week.png        Capture iPad 13 pouces en paysage, 2752 × 2064
  store/feature_graphic.png    Bannière, 1024 × 500
  store/icon.png               Icône, 512 × 512
```

Le dossier `outputs/` est ignoré par Git : tout se régénère à partir des sources. Les captures et la bannière sont des PNG sans transparence, comme Google Play et l’App Store les demandent. Les captures iPhone et iPad sont rendues avec les composants iOS de ForUI, dans un cadre et une barre d’état d’appareil Apple.

## Modifier les visuels

| Fichier | Contenu |
| --- | --- |
| [scenes.dart](scenes.dart) | Ordre des captures, légendes, écrans montrés et appareils |
| [demo_notebook.dart](demo_notebook.dart) | Carnet de démonstration : cours, réunions, pense-bête, liens et écrans de classe |
| [artwork.dart](artwork.dart) | Mise en page : fonds, cadres d’appareils, légendes, bannière et icône ; `StackedLayout` règle les mesures de chaque format |
| [capture.dart](capture.dart) | Ouverture de l’application, rendu et écriture des PNG |

Dans une légende, `highlight` désigne les mots du titre écrits en italique couleur caramel ; ils restent sur la même ligne. Les scènes `paper` placent la légende au-dessus de l’appareil, les scènes `roast` en dessous, sur fond torréfié. Les captures iPhone et iPad reprennent les scènes téléphone et tablette : une modification de légende vaut pour les deux stores.

L’agenda s’ouvre toujours sur le mardi 10 mars 2026 à 8 h 15, quel que soit le jour de la génération : l’application lit l’heure avec `package:clock`, que l’outil fixe à `DemoNotebook.moment`.
