# Compagnon mobile

> Le développement et la publication du compagnon Flutter sont en pause. Le tag Git `mobile-pause` conserve le projet avant cette transition. Sur téléphone, ouvrez le [carnet web](../carnet/README.md#installer-le-carnet) pour installer le carnet et suivre vos événements. Les instructions ci-dessous documentent la version Flutter conservée dans ce dépôt.

L’application Flutter pour Android et iOS permet de consulter son agenda hors ligne, de préparer une séance et d’ouvrir sa fiche depuis un rappel. Elle se connecte à toute instance Café Latte, y compris à un [carnet auto-hébergé](../carnet/AUTO-HEBERGEMENT.md).

<a href="screenshot.webp"><img src="screenshot.webp" width="960" alt="Agenda du jour, fiche d’une séance ouverte depuis l’agenda, puis paramètres de l’appareil et du carnet."></a>

## Connecter un carnet

À la première ouverture, le compagnon propose `https://carnet.cafe-latte.fr` par défaut. Connectez-vous avec la même adresse e-mail que sur le web et saisissez le code reçu. **Utiliser hors ligne** permet aussi de commencer sur le téléphone sans compte.

Pour une instance personnelle, touchez **Serveur du carnet** et saisissez son adresse avec `https://` ou `http://`, par exemple `http://192.168.1.42:3000`. Réservez HTTP à un réseau de confiance, car le code de connexion et les données du carnet y circulent en clair.

Vous pouvez changer de serveur dans **Paramètres → Mon compte → Serveur du carnet**. Les fiches et les modifications en attente restent associées à leur compte et à leur instance d’origine.

## Travailler hors ligne

- **Séances.** Chaque enregistrement est conservé dans SQLite. Les modifications repartent à la prochaine synchronisation, même après un redémarrage. Si la même fiche a changé sur deux appareils, ouvrez **Paramètres → Synchronisation** et choisissez la version à garder.
- **Nettoyage annuel.** Si le serveur efface une fiche modifiée hors ligne, l’accueil signale la copie locale à récupérer dans **Paramètres → Synchronisation**. Vous pouvez copier son texte même si une pièce jointe manque, l’exporter pour un autre carnet ou supprimer la copie. Seules les saisies en attente sont conservées. Elles ne repartent pas sur le serveur. Une sauvegarde ne rétablit pas les fiches effacées par le nettoyage annuel dans ce même carnet.
- **Rappels.** Choisissez un délai sur la fiche et autorisez les notifications. Touchez le rappel pour ouvrir la séance. Un rappel créé sur le web arrive après synchronisation du téléphone. Les notes terminées et les séances annulées sortent de la liste.
- **Calendrier du téléphone.** Dans **Paramètres → Agenda et calendriers → Calendrier du téléphone**, choisissez les types à copier puis touchez **Appliquer**. Le calendrier « Café Latte » affiche les horaires, le titre, la classe, le lieu et le statut des fiches datées. Les changements faits dans le carnet sont reportés à l’ouverture du compagnon ou après une modification, même hors ligne. Décochez un type pour retirer ses copies. Fermer le carnet les conserve.
- **PRONOTE.** Dans **Paramètres → PRONOTE**, scannez ou importez le QR professeur, ou utilisez vos identifiants PRONOTE directs. Le volet **Où trouver mon QR code ?** permet d’ouvrir votre ENT pour y accéder à PRONOTE. Depuis la séance, vous pouvez ensuite comparer puis [publier son contenu dans le cahier de textes](../carnet/README.md#relier-pronote-et-publier-une-séance).
- **Sauvegarde.** La rubrique **Paramètres → Sauvegarde du carnet** permet d’échanger le même [fichier JSON que le carnet web](../carnet/README.md#emporter-son-carnet). Pour exporter la dernière version du compte avec toutes ses pièces jointes, synchronisez d’abord le téléphone et gardez-le en ligne pendant l’export.

## Lancer en développement

Depuis `mobile/`, utilisez Flutter avec la version de Dart indiquée dans le [pubspec](pubspec.yaml). Prévoyez le SDK Android 37 pour Android ou Xcode sur macOS pour iOS.

```sh
flutter pub get
dart run slang
flutter run
```

Les traductions Dart sont générées localement. Relancez `dart run slang` après toute modification de [lib/i18n/fr](lib/i18n/fr) ou de [slang.yaml](slang.yaml), y compris après une mise à jour du dépôt, avant l’analyse, les tests ou la compilation.

Sur un émulateur Android, saisissez `http://10.0.2.2:3027` pour joindre le carnet lancé à la racine avec `pnpm dev:teacher`. Pour vérifier une modification, lancez `flutter analyze` puis `flutter test` depuis `mobile/`.

## Configurer une distribution

Copiez [.env.example](.env.example) dans `mobile/.env` et transmettez-le à Flutter avec `--dart-define-from-file=.env`. Ces valeurs publiques sont intégrées dans l’application. Utilisez cette option avec `flutter run`, `flutter build appbundle` ou `flutter build ipa`. Pour les stores, configurez aussi la signature de votre distribution.

| Réglage | Usage |
| --- | --- |
| `CAFELATTE_INSTANCE` | Adresse du carnet proposée au premier lancement, modifiable dans l’application. |
| `CAFELATTE_REVENUECAT_APPLE_KEY`, `CAFELATTE_REVENUECAT_GOOGLE_KEY` | Clés SDK publiques des boutiques pour l’instance définie à la compilation. |
| `CAFELATTE_SENTRY_DSN` | DSN public pour les rapports d’erreur du mobile. Vide par défaut. |

### Abonnements

Le compagnon utilise par défaut `fr.cafelatte` sur les deux boutiques. Pour distribuer votre propre compagnon avec achat intégré, reliez ses produits App Store et Google Play au même droit d’accès et aux packages correspondants de l’[offre RevenueCat du carnet web](../carnet/AUTO-HEBERGEMENT.md#proposer-un-abonnement) (mensuel et, si proposé, annuel), en suivant l’[intégration Flutter de RevenueCat](https://www.revenuecat.com/docs/getting-started/installation/flutter). Testez l’achat et la restauration sur TestFlight ou sur la piste interne Google Play.

Sur une instance tierce payante, **Abonnement au carnet** affiche le statut du compte. **Souscrire sur le web** ouvre le paiement de cette instance lorsque la distribution le permet. Le compagnon active ce lien en développement, sur l’App Store américain et dans un APK distribué directement compilé avec `--dart-define=CAFELATTE_DIRECT_DISTRIBUTION=true`. Dans les autres cas, l’utilisateur peut souscrire depuis son navigateur et choisir **Vérifier mon abonnement** dans l’application.

### Rapports d’erreur Sentry

Le DSN appartient à la version installée et s’applique aux carnets ouverts sur cet appareil. **Paramètres → Rapports d’erreur** affiche l’état des rapports et le domaine destinataire. Pour les désactiver dans une distribution, videz le DSN et recompilez.

## Note sur l’utilisation des agents de code

Ce projet a été créé par un humain (moi, [Hugo Delaunay](https://forge.apps.education.fr/hdelaunay)) à l’aide d’agents de code. Malgré cette utilisation de l’IA, cela ne veut pas dire que ce projet est du _slop_ : les lignes sont vérifiées, revues et parfois même écrites à la main !
