# Auto-héberger le carnet

Le **carnet** est la seule application à héberger pour utiliser Café Latte avec vos propres comptes. Il sert l’agenda dans le navigateur, envoie les codes de connexion et synchronise les appareils. La synchronisation est gratuite par défaut. Le compagnon mobile peut rejoindre votre instance en HTTPS, ou en HTTP sur un réseau de confiance. [Connecter le compagnon](../mobile/README.md#connecter-un-carnet)

[Installation](#installer-le-carnet) · [Première connexion](#vérifier-la-première-connexion) · [Mise à jour](#sauvegarder-et-mettre-à-jour) · [Options](#adapter-linstance) · [Cloudflare Workers](#déployer-sur-cloudflare-workers-avec-d1)

## Installer le carnet

Prévoyez un nom de domaine pointant vers votre serveur, un reverse proxy HTTPS et une messagerie capable d’envoyer les codes de connexion. Sur un serveur personnel, l’archive Node permet de démarrer sans installer Git, pnpm ou les outils de compilation. Pour Docker Compose, Workers, une vitrine associée ou des horaires de tâches personnalisés, [partez des sources](#depuis-les-sources).

### Installer en une commande

Utilisez Linux avec `curl`, `tar` et une version de [Node.js prise en charge](../package.json), par exemple Node 24 à partir de la version 24.15. Placez-vous dans un répertoire privé accessible en écriture au compte qui fera tourner le service. Remplacez l’adresse d’exemple par celle de votre carnet et exécutez la commande sans privilèges administrateur.

```sh
curl -fsSL https://forge.apps.education.fr/hdelaunay/cafe-latte/-/raw/main/carnet/setup.mts | node --input-type=module-typescript - https://carnet.exemple.fr
```

Le script cherche la dernière version stable du carnet, vérifie l’empreinte SHA-256 de l’archive puis crée le dossier `cafe-latte/` avec sa base SQLite et son fichier `.env`. Le secret et l’adresse du carnet y sont déjà renseignés. Le script refuse d’écraser un dossier existant. Vous pouvez préciser un autre dossier après l’adresse et choisir une version avec `--version X.Y.Z`.

Attendez le message **Carnet v… installé**. Passez à la [configuration de la messagerie](#configurer-la-messagerie) puis au [démarrage de l’archive](#archive-node).

### Vérifier le script avant de l’exécuter

La commande rapide exécute directement le script de la branche `main`. Pour examiner le script d’une version précise, téléchargez `setup.mts` depuis les [versions de La Forge](https://forge.apps.education.fr/hdelaunay/cafe-latte/-/releases). Comparez le résultat de `sha256sum setup.mts` à l’empreinte des notes de version, puis lancez le fichier avec le numéro choisi.

```sh
node setup.mts https://carnet.exemple.fr --version 0.1.0
```

### Depuis les sources

Récupérez le dépôt et préparez la configuration depuis sa racine. Pour retrouver les sources d’une version publiée, vous pouvez ajouter `--branch carnet-vX.Y.Z` à `git clone` en remplaçant `X.Y.Z` par son numéro.

```sh
git clone https://forge.apps.education.fr/hdelaunay/cafe-latte.git
cd cafe-latte
cp carnet/.env.example carnet/.env
chmod 600 carnet/.env
openssl rand -hex 32
```

Collez la valeur générée dans `CAFELATTE_SECRET` dans `carnet/.env`.

## Configurer la messagerie

Ouvrez **`cafe-latte/.env` pour l’archive** ou **`carnet/.env` depuis les sources**. Adaptez les lignes existantes aux coordonnées de votre instance. Voici un exemple avec un relais SMTP. [Autres services de messagerie](#choisir-un-service-de-messagerie)

```dotenv
CAFELATTE_PUBLIC_ORIGIN=https://carnet.exemple.fr
CAFELATTE_MAIL_DRIVER=smtp
CAFELATTE_MAIL_FROM=carnet@exemple.fr
CAFELATTE_SMTP_URL=smtps://utilisateur:mot-de-passe@smtp.exemple.fr:465
CAFELATTE_INSTANCE_OPERATOR=Nom de l’exploitant
CAFELATTE_INSTANCE_CONTACT=contact@exemple.fr
```

Gardez une copie privée du secret avec vos sauvegardes. Il protège notamment les jetons PRONOTE et les liens de calendrier. Laissez `CAFELATTE_SITE_ORIGIN` vide pour un carnet autonome. La navigation et le pied de page proposeront **À propos**.

### Réserver le carnet à certaines adresses

Par défaut, toute personne qui reçoit un code à son adresse peut ouvrir un compte. Pour réserver le carnet à vous-même ou à vos collègues, ajoutez les adresses complètes dans `.env`, séparées par des virgules.

```dotenv
CAFELATTE_ALLOWED_EMAILS=prof@exemple.fr,collegue@exemple.fr
```

Les majuscules et les espaces autour des adresses sont ignorés. Chaque alias doit figurer dans la liste. Une liste vide rouvre l’accès à toutes les adresses. Si vous utilisez la configuration TypeScript, le champ équivalent est `access.allowedEmails`, un tableau de chaînes.

Après une modification du fichier d’environnement, redémarrez le service Node ou relancez `docker compose --env-file carnet/.env up -d`. Sur Workers, appliquez la variable au Worker. Une adresse retirée cesse de recevoir des codes et perd son accès au serveur dès la prochaine requête, y compris avec une session web ou mobile déjà ouverte. Ses fiches et les copies déjà présentes sur ses appareils sont conservées.

### Protéger la demande de code

La protection est facultative. Pour l’activer sur le web et le compagnon, créez un widget **Managed** pour le nom d’hôte du carnet dans [Cloudflare Turnstile](https://dash.cloudflare.com/?to=/:account/turnstile). Il fonctionne également sur un serveur hébergé ailleurs.

Renseignez `CAFELATTE_TURNSTILE_SITE_KEY` et le secret `CAFELATTE_TURNSTILE_SECRET_KEY` sur le serveur, puis redémarrez ou redéployez le carnet. Utilisez son adresse publique dans `CAFELATTE_PUBLIC_ORIGIN`. Les champs TypeScript équivalents sont `turnstile.siteKey` et `turnstile.secretKey`. Laissez les deux vides pour désactiver la protection. Le compagnon utilise la configuration de l’instance choisie.


## Démarrer le serveur

### Archive Node

```sh
cd cafe-latte
node --env-file=.env server/index.mjs
```

Le carnet écoute sur `127.0.0.1:3000` derrière un proxy local. Faites pointer votre domaine vers ce port, par exemple avec la configuration Caddy ci-dessous. Si vous utilisez un gestionnaire de services, définissez le dossier de l’installation comme répertoire de travail. C’est là que le serveur retrouve `.env`, la base et les documents dans `.data/`.

### Docker Compose

```sh
docker compose --env-file carnet/.env up -d --build
docker compose --env-file carnet/.env logs -f cafe-latte
```

Le service écoute sur `127.0.0.1:3000`. Faites pointer votre reverse proxy HTTPS vers cette adresse. Compose règle `CAFELATTE_TRUSTED_PROXIES=1` pour ce proxy local. Le volume nommé `carnet` conserve la base dans `/app/data/cafe-latte.sqlite` entre deux reconstructions. Par exemple, avec Caddy sur la même machine, le bloc suivant suffit à relier le domaine au carnet. [Configuration Compose](../compose.yaml)

```caddyfile
carnet.exemple.fr {
    reverse_proxy 127.0.0.1:3000
}
```

### Node et SQLite depuis les sources

Utilisez les versions de Node et de pnpm indiquées dans le [package.json](../package.json). Donnez au compte système qui lance le carnet un répertoire persistant en écriture. Dans `carnet/.env`, réglez par exemple `CAFELATTE_SQLITE_PATH=/srv/cafe-latte/data/carnet.sqlite`.

```sh
pnpm install --frozen-lockfile
pnpm build:carnet
HOST=127.0.0.1 PORT=3000 pnpm start
```

Le serveur charge `carnet/.env` au démarrage et applique le schéma à la première ouverture de la base. Faites tourner la commande de démarrage sous votre gestionnaire de services et dirigez le reverse proxy HTTPS vers le port 3000. Réglez `CAFELATTE_TRUSTED_PROXIES` sur le nombre de proxys de confiance (généralement `1`). Le carnet utilisera l’adresse du visiteur transmise dans `X-Forwarded-For` pour limiter les demandes de code par visiteur plutôt que pour tout le proxy.

### Vérifier la première connexion

1. Ouvrez `/inscription` sur le domaine du carnet. Demandez un code à votre adresse et vérifiez sa réception.
2. Connectez-vous et créez une fiche. Depuis un autre navigateur ou le compagnon mobile, connectez-vous à **la même instance avec la même adresse** et vérifiez que la fiche apparaît.
3. Vérifiez `/conditions` et `/confidentialite`. Ces pages reprennent l’exploitant, son contact, les prestataires et les durées configurés sur le carnet.

Si l’inscription est indisponible, ouvrez `/api/instance` et regardez `emailLogin`. La valeur `false` invite à vérifier le secret (au moins 32 caractères) et la configuration de la messagerie. La valeur `true` indique que le carnet est prêt à demander un envoi. Seule la réception du code confirme le bon fonctionnement de la chaîne.

## Sauvegarder et mettre à jour

### Installation par archive

1. **Arrêtez le service** et sauvegardez `cafe-latte/.env` et toute l’arborescence `cafe-latte/.data/` sur un autre support. Prévoyez assez de place pour une seconde copie de l’installation.
2. Depuis le dossier parent de `cafe-latte/`, lancez la mise à jour. Si vous aviez choisi un autre nom de dossier, ajoutez-le après `--upgrade`. Avec un [script téléchargé et vérifié](#vérifier-le-script-avant-de-lexécuter), utilisez `node setup.mts --upgrade`.

   ```sh
   curl -fsSL https://forge.apps.education.fr/hdelaunay/cafe-latte/-/raw/main/carnet/setup.mts | node --input-type=module-typescript - --upgrade
   ```

3. Comparez le nouveau `.env.example` avec votre `.env`, puis redémarrez le service. Vérifiez la connexion, une fiche et une pièce jointe.

Le script copie uniquement `.env` et `.data/` dans la nouvelle installation. Gardez donc les fichiers personnalisés en dehors du dossier installé et conservez le chemin SQLite par défaut. Les migrations et la vérification SQLite s’effectuent sur la copie avant le remplacement. Une installation déjà à jour reste intacte. L’option `--version X.Y.Z` permet de viser une version précise.

Le dossier voisin `cafe-latte.backup-v…` contient l’ancienne installation complète, avec ses secrets. En cas de problème, arrêtez le service, déplacez le dossier actuel de côté, puis redonnez le nom `cafe-latte` à la sauvegarde avant de redémarrer. Les données saisies depuis la mise à jour resteront dans le dossier écarté. Supprimez les anciennes copies selon votre politique de conservation.

### Installation depuis les sources

Sauvegardez **la base, le dossier `files` et la configuration**, y compris `CAFELATTE_SECRET`. Le dossier `files`, placé à côté de la base, contient les documents déposés par les enseignants. Avec SQLite, la commande `.backup` permet une copie cohérente pendant que le carnet fonctionne. Sur le serveur Node, placez-vous dans un répertoire de sauvegarde privé puis lancez la commande suivante avec l’outil `sqlite3`. Adaptez le chemin si votre base se trouve ailleurs.

```sh
sqlite3 /srv/cafe-latte/data/carnet.sqlite ".backup 'carnet-sauvegarde.sqlite'"
cp -a /srv/cafe-latte/data/files ./files
```

Copiez le dossier après la base. Un document déposé entre les deux copies est simplement ignoré à la restauration, puisqu’aucune fiche de la base ne le cite.

Avec Compose, vous pouvez arrêter temporairement le service, sauvegarder tout le contenu du volume `carnet`, puis redémarrer le service. Vérifiez votre copie en la restaurant sur une instance de test avec le même secret. Pour transférer seulement les fiches d’un enseignant, le carnet propose un [export depuis Mon compte](README.md#emporter-son-carnet).

Avant une mise à jour, faites une sauvegarde. Après avoir récupéré les nouvelles sources, relancez la commande Compose avec `--build` ou, sur Node, réinstallez les dépendances, recompilez le carnet et redémarrez le service.

## Adapter l’instance

Le [modèle d’environnement](.env.example) répertorie les variables. Vous pouvez aussi fixer les paramètres dans [la configuration TypeScript de l’instance](cafe-latte.config.ts) avant de compiler. Chaque valeur explicite y a priorité sur sa variable d’environnement, puis le carnet applique ses valeurs par défaut. Conservez les secrets dans l’environnement du serveur. Les champs, leurs unités et les valeurs par défaut sont documentés dans [server/config.ts](server/config.ts).

### Choisir un service de messagerie

| Transport (`CAFELATTE_MAIL_DRIVER`) | Paramètres |
| --- | --- |
| `smtp` | `CAFELATTE_MAIL_FROM` et `CAFELATTE_SMTP_URL`. Encodez les caractères réservés de l’identifiant et du mot de passe dans l’URL. Sur Workers, utilisez `smtps://` avec TLS dès la connexion. |
| `resend` | `CAFELATTE_MAIL_FROM` et `CAFELATTE_RESEND_API_KEY`. |
| `cloudflare` | `CAFELATTE_MAIL_FROM` sur un domaine d’envoi activé et une liaison `send_email` nommée `EMAIL`. |
| `simplemailer-free` ou `simplemailer-template` | `CAFELATTE_SIMPLEMAILER_URL` (répertoire de `send.php`) et `CAFELATTE_SIMPLEMAILER_API_KEY`. Le relais gère l’expéditeur. |

En mode `auto`, le serveur de production choisit Resend si sa clé est présente, puis la liaison Cloudflare si disponible, puis SMTP. Avec SimpleMailer en mode modèle, exportez le message français avec `node carnet/scripts/export-mail-template.ts > code-connexion.fr.json`. Utilisez ce JSON pour `template.locales.fr` dans le `config.php` du relais. Il reçoit les paramètres `code` et `minutes`.

### Régler les durées et la confidentialité

La tâche Nitro `db:cleanup` s’exécute au début de chaque heure par défaut. Elle supprime les codes, sessions, compteurs de demandes et vérifications de PIN expirés. Elle retire aussi les fichiers sans référence active après le délai `unusedFileHours`. Gardez le processus Node en fonctionnement. Pour modifier l’horaire, réglez `cleanupCron` avant la compilation.

Pour documenter votre instance, indiquez l’hébergeur, le service de messagerie, les prestataires, leurs lieux de traitement et les durées réelles de conservation des journaux, des sauvegardes et des justificatifs de facturation. Les champs `privacy.providers` et `privacy.infrastructureRetention` alimentent la page **Confidentialité**. Si vous activez Sentry avec `CAFELATTE_SENTRY_DSN`, précisez aussi le prestataire et la durée de conservation des rapports. Le [réglage du mobile](../mobile/README.md#rapports-derreur-sentry) est indépendant.

Pour préparer le registre de votre instance, distinguez les adresses e-mail et sessions, les fiches pédagogiques et leurs fichiers, les liaisons PRONOTE et, le cas échéant, les données d’abonnement. Relevez pour chacun les destinataires, les durées et la procédure d’effacement, sauvegardes comprises. Pour une instance partagée avec un établissement, convenez avec lui des accès autorisés, notamment pour la liaison PRONOTE. [Modèle de registre de la CNIL](https://www.cnil.fr/fr/RGPD-le-registre-des-activites-de-traitement) · [Conditions d’Index Éducation](https://www.index-education.com/fr/conditions-generales-de-vente.php)

### Relier un établissement

Les enseignants peuvent utiliser le carnet avec les portails déjà pris en charge. Pour un domaine PRONOTE supplémentaire, renseignez `CAFELATTE_PRONOTE_HOSTS`. Pour ajouter un ENT, `CAFELATTE_PRONOTE_ENT_PORTALS` accepte un objet JSON associant le nom du portail à son adresse HTTPS. [Catalogue des ENT](shared/ent-portals.ts) · [Parcours professeur](README.md#relier-pronote-et-publier-une-séance)

Pour actualiser les emplois du temps lorsque le carnet est fermé, le plus simple est de régler `CAFELATTE_CALENDAR_REFRESH_CRON`, par exemple `*/5 * * * *`, avant la compilation. La tâche Nitro `calendar:refresh` traite alors à chaque passage jusqu’à 24 calendriers arrivés à échéance, trois à la fois, et s’arrête si PRONOTE limite les connexions. Vous pouvez aussi utiliser un planificateur externe. Configurez alors un secret dédié `CAFELATTE_CALENDAR_CRON_SECRET` d’au moins 32 caractères et faites exécuter cette commande chaque minute avec les deux variables disponibles dans son environnement.

```sh
curl --fail --silent --show-error -X POST "$CAFELATTE_PUBLIC_ORIGIN/api/maintenance/calendar" \
  -H "Authorization: Bearer $CAFELATTE_CALENDAR_CRON_SECRET" -H 'Content-Type: application/json' -d '{}'
```

Chaque appel traite un lot de calendriers en attente. `CAFELATTE_CALENDAR_REFRESH_MINUTES` fixe le délai entre deux actualisations d’un même calendrier (60 minutes par défaut).

### Proposer un abonnement

Gardez `CAFELATTE_BILLING_MODE=free` pour une instance gratuite. Pour proposer un abonnement, utilisez un projet RevenueCat propre à votre instance.

1. Créez une configuration **RevenueCat Billing** pour le web et connectez votre compte Stripe. Créez le produit récurrent, un droit d’accès et une offre courante. Associez le produit au droit et au package mensuel (`$rc_monthly`). [Configuration des paiements web](https://www.revenuecat.com/docs/web/overview)
2. Passez `CAFELATTE_BILLING_MODE` à `revenuecat`. Renseignez `CAFELATTE_REVENUECAT_PROJECT_ID`, la clé web publique (`CAFELATTE_REVENUECAT_WEB_KEY`), le droit (`CAFELATTE_REVENUECAT_ENTITLEMENT`, par défaut `carnet`) et la clé serveur v2 (`CAFELATTE_REVENUECAT_SECRET_KEY`) autorisée à lire les abonnements (`customer_information:subscriptions:read`).
3. Sur une instance de test, réglez `CAFELATTE_REVENUECAT_ENVIRONMENT=sandbox` avec une clé web de test. Vérifiez l’achat, la synchronisation sur un autre appareil, puis la résiliation et l’expiration. En production, utilisez la clé web de production et l’environnement `production`. [Abonnements sur le mobile](../mobile/README.md#abonnements)

Pour proposer aussi un paiement annuel, créez un second produit renouvelé tous les ans, associez-le au même droit et ajoutez-le au package annuel (`$rc_annual`) de l’offre courante. Renseignez ensuite `CAFELATTE_BILLING_ANNUAL_PRICE` avec le montant annuel complet et sa devise (par exemple `24 €`). La vitrine et le carnet proposent alors les deux périodicités. Laissez ce champ vide pour proposer uniquement le paiement mensuel sur le web.

#### Offrir la synchronisation à certains comptes

Pour utiliser votre propre instance payante gratuitement ou inviter des collègues, renseignez les adresses complètes dans `.env`, puis appliquez la configuration comme pour la [liste des adresses autorisées](#réserver-le-carnet-à-certaines-adresses).

```dotenv
CAFELATTE_BILLING_EXEMPT_EMAILS=prof@exemple.fr,collegue@exemple.fr
```

Le champ TypeScript équivalent est `billing.exemptEmails`. La liste est privée et vide par défaut. Si vous restreignez aussi les connexions avec `CAFELATTE_ALLOWED_EMAILS`, le compte doit figurer dans les deux listes.

Après vérification de son adresse par code, le compte peut synchroniser ses fiches. La rubrique **Abonnement** affiche « Accès offert par cette instance » sur le web et le mobile. Retirer une adresse rétablit la vérification habituelle de son abonnement. Si la personne avait déjà souscrit, elle peut résilier le renouvellement auprès de la boutique d’origine.

### Ajouter une vitrine

Si vous souhaitez présenter votre instance, publiez la vitrine statique et renseignez son adresse dans `CAFELATTE_SITE_ORIGIN` avant de recompiler le carnet. Les liens de navigation mèneront aux fonctionnalités, aux tarifs et à la FAQ. [Configurer et publier la vitrine](../vitrine/README.md)

## Déployer sur Cloudflare Workers avec D1

Sur Workers, utilisez D1 pour le stockage du carnet. Installez les dépendances du dépôt puis préparez le Worker et les migrations depuis la racine.

```sh
NITRO_PRESET=cloudflare-module pnpm build:carnet
pnpm db:prepare
```

Créez la base D1 de votre instance. Dans votre manifeste Wrangler, renseignez le nom du Worker, sa date de compatibilité et l’identifiant de votre base. Indiquez le point d’entrée `carnet/.output/server/index.mjs`, les assets `carnet/.output/public` (liaison `ASSETS`), le drapeau `nodejs_compat` et la liaison D1 `DATABASE` avec `migrations_dir` pointant vers `carnet/migrations`. Ces chemins sont relatifs à un manifeste placé à la racine. Créez un bucket R2 privé et liez-le sous le nom `FILES` : il reçoit les documents déposés par les enseignants. Sans cette liaison, les dépôts de fichiers sont refusés. Ajoutez un déclencheur cron identique à `cleanupCron` (en UTC), et un second identique à `calendar.refreshCron` si vous l’avez réglé.

Définissez les paramètres publics dans `vars` et enregistrez le secret du carnet et les clés privées avec `pnpm exec wrangler secret put NOM`. Avec le manifeste de votre instance, appliquez `pnpm exec wrangler d1 migrations apply DATABASE --remote` avant `pnpm exec wrangler deploy`, puis vérifiez la première connexion. Le dépôt fournit aussi un [essai entièrement local avec D1](README.md#développer-et-tester).

### Passage à la rentrée

Chaque année, le nettoyage efface les séances, réunions, conseils et tâches datées
qui ont pris fin avant le 30 août à 0 h dans le fuseau horaire de l’agenda. Les fichiers encore utilisés
dans « Mes séances » sont conservés, ainsi que les niveaux, chapitres, notes, liens et écrans.
Du 1er juin au 29 août inclus, le carnet invite les enseignants à sauvegarder leurs données.
La première exécution programme la prochaine rentrée. Pour conserver tout l’historique,
réglez `annualReset: false` dans `cafe-latte.config.ts` ou `CAFELATTE_ANNUAL_RESET=false`.
