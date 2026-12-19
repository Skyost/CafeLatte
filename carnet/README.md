# Carnet

Le carnet réunit l’agenda et le cahier de textes dans une même interface. Chaque séance regroupe le cours, les devoirs, les documents et la préparation. Le serveur Nitro synchronise ces fiches, les pense-bêtes, les écrans de classe et les liens entre vos appareils.

**Pour installer votre propre instance**, suivez le [guide d’auto-hébergement](AUTO-HEBERGEMENT.md). Il couvre la messagerie, le stockage et les sauvegardes.

## Essayer le carnet

Depuis la racine du dépôt, `pnpm dev` ouvre le serveur sur le port 3000 (voir [Essayer en local](../README.md#essayer-en-local)). Le carnet local permet de préparer une séance dans ce navigateur. Pour essayer la synchronisation, inscrivez-vous, créez une fiche et connectez un second appareil avec la même adresse.

Dans l’agenda, l’icône PDF exporte la sélection affichée. La vue **Jour** détaille le contenu et les devoirs en portrait. La vue **Semaine** présente les créneaux en paysage. Si vous fermez une fiche en cours de saisie, rouvrez-la pour reprendre le brouillon. Pour un nouvel événement, revenez au même jour.

## Installer le carnet

Ouvrez le carnet dans votre navigateur, puis **Mon compte → Installer le carnet**. Utilisez le bouton d’installation si le navigateur le propose. Sur iPhone et iPad, choisissez **Partager → Sur l’écran d’accueil** dans Safari. Sur Android, recherchez **Ajouter à l’écran d’accueil** dans le menu du navigateur.

Le raccourci ouvre `/carnet`. Avec un compte, connectez-vous au même serveur avec la même adresse e-mail. Pour un carnet local, sauvegardez vos fiches avant de changer de navigateur ou d’environnement de stockage.

## Ajouter des événements à son calendrier

- **Une seule date** — Dans une fiche datée, ouvrez **Calendrier et rappel**. Choisissez éventuellement un rappel, puis ajoutez la fiche à votre calendrier. Ouvrez le fichier `.ics` téléchargé. Cette copie fonctionne aussi avec le carnet local et ne suit pas les modifications ultérieures.
- **Un agenda actualisé** — Avec un compte, ouvrez **Mon compte → Abonnement au calendrier**. Choisissez les types de fiches, créez un lien privé, puis touchez **S’abonner** pour ouvrir votre application de calendrier. Si rien ne s’ouvre, copiez le lien et ajoutez-y un abonnement par URL. Vous pouvez modifier la sélection en gardant la même adresse ou révoquer le lien pour tous les lecteurs.

Les événements renvoient à leur fiche dans le carnet. Le calendrier externe choisit la fréquence de mise à jour et peut ignorer les rappels. Le flux écarte les fiches masquées, les séances annulées ou absentes et les tâches terminées. Toute personne disposant du lien peut consulter les événements sélectionnés. Les contenus des cours, devoirs et pièces jointes restent dans le carnet.

## Rouvrir le carnet local sans connexion

Sur une instance compilée, en HTTPS ou sur localhost, ouvrez le carnet local en ligne. Attendez la mention **Disponible hors ligne** sous **Carnet local**. Vous pourrez ensuite rouvrir `/carnet` dans ce profil de navigateur, saisir vos cours avec l’éditeur et les enregistrer sans connexion. Si le navigateur efface les fichiers de l’application, ouvrez de nouveau le carnet en ligne. Effacer toutes les données du site supprime aussi vos fiches. Gardez une sauvegarde à part.

Le service worker conserve la page d’ouverture anonyme et les ressources publiques de la version installée. Les réponses de l’API, les fichiers de compte et les échanges PRONOTE restent hors du cache. Les calendriers distants et la synchronisation nécessitent une connexion. Le serveur de développement n’installe pas le service worker.

## Relier PRONOTE et envoyer une séance

1. Dans **Carnet → Pronote**, importez le QR d’ajout de compte mobile de votre Espace Professeurs, puis saisissez son code temporaire. Si vous passez par un ENT, le volet **Où trouver mon QR code ?** permet d’ouvrir votre portail et explique comment obtenir le QR. Les identifiants PRONOTE directs sont aussi acceptés lorsque l’établissement les propose.
2. Choisissez **Rafraîchir la liste des cours**. Les cours rejoignent l’agenda avec les changements transmis par l’établissement. Une séance annulée apparaît barrée. **À vérifier** signale une séance qui a disparu du flux.
3. Ouvrez une séance et choisissez **Enregistrer et synchroniser le cahier** pour comparer le contenu et les devoirs. Vous pouvez reprendre la version de PRONOTE ou choisir le champ à envoyer avec **Envoyer vers PRONOTE**. Le serveur relit la séance pour confirmer l’écriture.
4. Pour passer de « Cours » à « TP », par exemple, choisissez **Changer le type** sur le bloc concerné, puis **Enregistrer le type**. Les catégories et les droits de saisie dépendent de l’établissement. Les cahiers verrouillés restent consultables.

Pour remplir plusieurs séances à la suite, choisissez **Saisie du cahier** dans l’agenda. La semaine reste à gauche et le cahier de la séance choisie s’ouvre à droite. Passer à une autre séance enregistre la précédente. Cochez **Envoyer vers PRONOTE à chaque enregistrement** pour l’envoyer au passage : un message confirme l’envoi, et la fenêtre habituelle ne s’ouvre qu’en cas de conflit ou de question. Dans chaque séance, **Visibilité dans PRONOTE** fixe la date à partir de laquelle les élèves voient le contenu et le travail à faire.

Le carnet conserve la dernière version commune pour repérer ce qui a changé de chaque côté. Si les deux versions ont évolué, vous choisissez celle à garder. Les évaluations liées et les devoirs ciblés se modifient dans PRONOTE.

Une séance s’ouvre aussitôt avec la dernière version enregistrée, puis se met à jour avec la relecture de PRONOTE. Si vous avez commencé à écrire, vos modifications sont conservées et l’enregistrement les reporte sur la version actualisée.

Pour cette relecture, le serveur garde l’emploi du temps de la semaine en mémoire jusqu’à deux minutes. Un cours déplacé ou annulé entre-temps apparaît donc à la relecture suivante. L’envoi relit toujours la séance en entier. Lorsque l’établissement ouvre l’onglet **Cahier de textes → Planning** au compte, une seule requête relit la semaine d’une classe, et la lecture séance par séance prend le relais dès qu’un élément manque. Ce chemin suit le client web de PRONOTE 2026, mais il n’a pas encore été vérifié avec un compte qui dispose de cet onglet.

## Emporter son carnet

Ouvrez **Mon compte → Sauvegarde du carnet**. Choisissez **Sauvegarder**. Le fichier JSON contient les fiches et les documents déposés dans Café Latte. Conservez-le dans un emplacement privé. Les connexions, les jetons et les brouillons en cours de saisie sont exclus de l’archive. Les documents hébergés chez PRONOTE nécessitent de relier à nouveau l’établissement sur le carnet de destination.

Sur le web ou le téléphone, ouvrez la même rubrique et choisissez votre sauvegarde. Vérifiez le nombre de fiches et de fichiers, puis confirmez. La restauration ajoute les fiches manquantes, rétablit les fiches supprimées et conserve les versions déjà présentes. Vous pouvez reprendre un import interrompu avec le même fichier.

## Développer et tester

Les commandes ci-dessous se lancent à la racine, après l’installation des dépendances.

| Commande | Usage |
| --- | --- |
| `pnpm dev:teacher` | Second serveur sur le port 3027 pour le parcours professeur ou l’émulateur Android. Il partage par défaut la base locale de `pnpm dev`. |
| `pnpm --dir carnet dev --billing-test` | Essai d’un abonnement avec des clés RevenueCat sandbox et une base de test distincte. |
| `pnpm dev:cloudflare` | Développement local sur D1 avec rechargement du carnet (port 8788) et de la vitrine (port 8787). |
| `pnpm preview:cloudflare` | Prévisualisation des deux applications compilées sur les mêmes ports. Arrêtez d’abord les serveurs de développement. |

Les deux modes Cloudflare utilisent Wrangler en local et partagent la base de `.cloudflare/state/`. La clé de l’instance est créée au premier lancement dans `dev/cloudflare/.dev.vars`. Pour tester l’envoi des codes en mode compilé, ajoutez les réglages de votre messagerie de test dans ce fichier.

L’interface Vue est dans [app/](app/), l’API et les adaptateurs SQLite et D1 dans [server/](server/). Les clients et le serveur échangent des [fiches versionnées](shared/planner.ts). La comparaison avec PRONOTE est implémentée dans [journal.ts](server/utils/journal.ts).

## Publier une version sur La Forge

Le carnet suit ses propres tags `carnet-vX.Y.Z`. Le même tag donne accès aux sources de [la vitrine](../vitrine/README.md), à compiler avec les adresses de votre instance.

Depuis la racine du dépôt, sur `main`, commencez par ces deux commandes locales. Elles fonctionnent sans jeton.

```sh
pnpm run release:preview
pnpm run bundle:carnet
```

La première affiche le numéro proposé et les notes tirées des commits du carnet et des composants partagés. La seconde produit `carnet/dist/cafe-latte-carnet.tar.gz` pour Node et SQLite. Elle ignore le fichier `.env` local. Gardez la configuration TypeScript du dépôt générique.

Pour publier, synchronisez `main` avec La Forge, vérifiez que le dépôt est propre et que Git peut pousser la branche et le tag. Rendez un jeton GitLab ayant la portée `api` et les droits de publication sur le projet disponible dans la variable d’environnement `GITLAB_TOKEN` de votre terminal. Lancez ensuite **`pnpm run release`**. Vous pouvez imposer un numéro stable, par exemple `pnpm run release 0.1.0` pour la première publication.

[release-it](.release-it.ts) met à jour `carnet/package.json`, compile l’archive, lance les tests du carnet et prépare `carnet/CHANGELOG.md`. Après confirmation, il pousse le commit et le tag, dépose l’archive et [le script d’installation](setup.mts) dans le registre GitLab et crée la [publication](https://forge.apps.education.fr/hdelaunay/cafe-latte/-/releases) avec leurs empreintes SHA-256. Le déploiement des instances reste indépendant.

Si l’envoi échoue après le push, vérifiez que la publication est absente de La Forge. Restez sur le commit du tag et conservez l’archive dans `carnet/dist/`. La commande `pnpm run release --no-increment` reprend l’envoi sans nouveau commit ni nouveau tag.

## Note sur l’utilisation des agents de code

Ce projet a été créé par un humain (moi, [Hugo Delaunay](https://forge.apps.education.fr/hdelaunay)) à l’aide d’agents de code. Malgré cette utilisation de l’IA, cela ne veut pas dire que ce projet est du _slop_ : les lignes sont vérifiées, revues et parfois même écrites à la main !
