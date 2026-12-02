# Visuels des stores

Cet outil génère les visuels de la fiche Google Play à partir de l’application elle-même : six captures pour téléphone, quatre pour tablette, la bannière et l’icône. Il remplit un carnet de démonstration, ouvre chaque écran dans un test de widgets, puis place la capture dans un cadre d’appareil avec une légende, aux couleurs et dans les polices de l’application.

Depuis `mobile/`, après `flutter pub get` :

```sh
tool/screenshots/generate.sh
```

La génération prend une dizaine de secondes et n’a besoin ni d’émulateur ni d’écran. Pour ne refaire qu’une partie, filtrez les tests par nom : `--name phone`, `--name tablet`, `--name "feature graphic"`, `--name icon` ou `--name "phone 3_board"`.

## Fichiers produits

```text
tool/screenshots/outputs/
  raw/phone/1_day.png          Écran brut de l’application, 1170 × 2532
  raw/tablet/1_week.png        Écran brut sur tablette, 2560 × 1600
  store/phone/1_day.png        Capture de la fiche, 1080 × 1920
  store/tablet/1_week.png      Capture tablette, 2560 × 1440
  store/feature_graphic.png    Bannière, 1024 × 500
  store/icon.png               Icône, 512 × 512
```

Le dossier `outputs/` est ignoré par Git : tout se régénère à partir des sources. Les captures et la bannière sont des PNG sans transparence, comme Google Play les demande.

## Modifier les visuels

| Fichier | Contenu |
| --- | --- |
| [scenes.dart](scenes.dart) | Ordre des captures, légendes, écrans montrés et appareils |
| [demo_notebook.dart](demo_notebook.dart) | Carnet de démonstration : cours, réunions, pense-bête, liens et écrans de classe |
| [artwork.dart](artwork.dart) | Mise en page : fonds, cadres d’appareils, légendes, bannière et icône |
| [capture.dart](capture.dart) | Ouverture de l’application, rendu et écriture des PNG |

Dans une légende, `highlight` désigne les mots du titre écrits en italique couleur caramel ; ils restent sur la même ligne. Les scènes `paper` placent la légende au-dessus du téléphone, les scènes `roast` en dessous, sur fond torréfié.

L’agenda s’ouvre toujours sur le mardi 10 mars 2026 à 8 h 15, quel que soit le jour de la génération : l’application lit l’heure avec `package:clock`, que l’outil fixe à `DemoNotebook.moment`.
