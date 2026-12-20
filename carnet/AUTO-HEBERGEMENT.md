# Auto-héberger le carnet

Le **carnet** est la seule application à héberger pour utiliser Café Latte avec vos propres comptes. Il sert l’agenda dans le navigateur, envoie les codes de connexion et synchronise les appareils. La synchronisation est gratuite par défaut. Les téléphones utilisent le même carnet web.

[Choisir une méthode](#choisir-une-méthode) · [Archive Node](#installer-avec-larchive-node) · [Docker Compose](#installer-avec-docker-compose) · [Sources](#installer-depuis-les-sources) · [Cloudflare Workers](#déployer-sur-cloudflare-workers) · [Configuration](#configurer-linstance) · [Options](#options-avancées)

## Choisir une méthode

Dans tous les cas, prévoyez :

- un nom de domaine qui pointe vers votre serveur, et un certificat HTTPS ;
- un service capable d’envoyer les codes de connexion par e-mail (relais SMTP, Resend, Cloudflare ou SimpleMailer).

| Méthode | Il faut installer | Emplacement des données | Limites |
| --- | --- | --- | --- |
| [Archive Node](#installer-avec-larchive-node) (recommandée) | Linux, `curl`, `tar` et Node.js | `cafe-latte/.env` et `cafe-latte/.data/` | Horaires des tâches non modifiables. Pas de vitrine associée. |
| [Docker Compose](#installer-avec-docker-compose) | Git et Docker | `carnet/.env` et le volume Docker `carnet` | Recompilation à chaque mise à jour. |
| [Sources avec Node](#installer-depuis-les-sources) | Git, Node.js et pnpm | `carnet/.env` et le dossier de `CAFELATTE_SQLITE_PATH` | Recompilation à chaque mise à jour. |
| [Cloudflare Workers](#déployer-sur-cloudflare-workers) | Git, Node.js, pnpm et un compte Cloudflare | Base D1 et bucket R2 | Configuration Wrangler à écrire. |

Les versions de Node.js et de pnpm prises en charge sont indiquées dans le [package.json](../package.json) : par exemple, Node 24.15 ou plus récent dans la branche 24.

Les données sont **une base SQLite** et **un dossier `files`** placé à côté d’elle, qui contient les documents déposés par les enseignants. Sauvegardez-les avec le fichier `.env`. Le secret `CAFELATTE_SECRET` protège notamment les jetons PRONOTE et les liens de calendrier. Sans lui, une sauvegarde est inutilisable.

## Installer avec l’archive Node

Cette méthode ne demande ni Git, ni pnpm, ni outils de compilation. Le script d’installation se charge aussi des mises à jour.

### Installer

Placez-vous dans un répertoire privé, appartenant au compte système qui fera tourner le service, par exemple `/home/carnet`. Sans privilèges administrateur, lancez la commande suivante avec l’adresse de votre carnet :

```sh
curl -fsSL https://forge.apps.education.fr/hdelaunay/cafe-latte/-/raw/main/carnet/setup.mts | node --input-type=module-typescript - https://carnet.exemple.fr
```

Le script télécharge la dernière version stable, vérifie l’empreinte SHA-256 de l’archive, puis crée le dossier `cafe-latte/`. Ce dossier contient le serveur, une base SQLite vide dans `.data/` et un fichier `.env` où le secret et l’adresse du carnet sont déjà renseignés. Le script ne remplace jamais un dossier existant. Vous pouvez indiquer un autre nom de dossier après l’adresse, et choisir une version avec `--version X.Y.Z`.

Ajoutez `--service` à la fin de la commande pour que le carnet [démarre automatiquement](#démarrer) en service systemd.

Attendez le message **Carnet v… installé**, puis, dans `cafe-latte/.env`, [configurez la messagerie et l’exploitant](#configurer-linstance).

#### Vérifier le script avant de l’exécuter

La commande ci-dessus exécute directement le script de la branche `main`. Pour examiner d’abord le script d’une version précise, téléchargez `setup.mts` depuis les [versions de La Forge](https://forge.apps.education.fr/hdelaunay/cafe-latte/-/releases). Comparez le résultat de `sha256sum setup.mts` à l’empreinte indiquée dans les notes de version, puis lancez le fichier avec le numéro de cette version :

```sh
node setup.mts https://carnet.exemple.fr --version 0.1.0
```

### Démarrer

#### Avec l’option `--service`

Le script crée un service systemd à votre nom, `cafe-latte.service` dans `~/.config/systemd/user/`, puis le démarre. Il ne demande pas de droits administrateur. Le carnet redémarre alors en cas d’erreur et à chaque démarrage du serveur. Après une modification de `.env`, et notamment après avoir configuré la messagerie, relancez-le :

```sh
systemctl --user restart cafe-latte
systemctl --user status cafe-latte
journalctl --user -u cafe-latte -f
```

Sans session ouverte, systemd arrête normalement les services d’un compte. Le script autorise donc votre compte à garder ses services actifs avec `loginctl enable-linger`. Si votre système réserve ce réglage aux administrateurs, le script affiche la commande à faire lancer avec `sudo`.

Pour ajouter le service à une installation existante, lancez la [mise à jour](#sauvegarder-et-mettre-à-jour) avec `--upgrade --service`, même si le carnet est déjà à jour.

#### Sans service

Lancez le serveur depuis le dossier de l’installation, qui contient `.env` et `.data/` :

```sh
cd cafe-latte
node --env-file=.env server/index.mjs
```

Pour le faire tourner durablement, vous pouvez aussi écrire votre propre service, sur le modèle de celui [des sources](#démarrer-2).

#### Dans les deux cas

Le carnet écoute sur `127.0.0.1:3000`. Le fichier `.env` créé par le script règle déjà `CAFELATTE_TRUSTED_PROXIES=1` pour le reverse proxy local. Il reste à [configurer le reverse proxy](#configurer-le-reverse-proxy).

### Sauvegarder et mettre à jour

Si vous avez conservé un script `setup.mts` de la version 0.3.0 ou antérieure, téléchargez le nouveau script avant de mettre à jour. Celui-ci reconnaît les tags communs `vX.Y.Z` et les anciens tags `carnet-vX.Y.Z`. La commande ci-dessous utilise déjà le script à jour.

1. Copiez `cafe-latte/.env` et tout le dossier `cafe-latte/.data/` sur un autre support, carnet arrêté. Vérifiez qu’il reste assez de place pour une seconde copie de l’installation.
2. Depuis le dossier qui contient `cafe-latte/`, lancez la mise à jour. Si vous aviez choisi un autre nom de dossier, ajoutez-le après `--upgrade`. Avec un [script téléchargé et vérifié](#vérifier-le-script-avant-de-lexécuter), lancez plutôt `node setup.mts --upgrade`.

   ```sh
   curl -fsSL https://forge.apps.education.fr/hdelaunay/cafe-latte/-/raw/main/carnet/setup.mts | node --input-type=module-typescript - --upgrade
   ```

3. Comparez le nouveau `.env.example` avec votre `.env`, ajoutez les nouvelles variables utiles, puis redémarrez le carnet. Vérifiez la connexion, une fiche et une pièce jointe.

Si vous avez installé le service avec `--service`, le script l’arrête avant de copier les données et le relance ensuite, même en cas d’échec. Sinon, arrêtez le carnet avant la mise à jour.

Le script applique les migrations et vérifie la base sur une copie avant de remplacer l’installation. Une installation déjà à jour reste intacte, et un retour à une version antérieure est refusé. Seuls `.env` et `.data/` sont repris dans la nouvelle installation : gardez vos autres fichiers en dehors de `cafe-latte/`. N’utilisez pas de lien symbolique dans `.data/`, et ne changez pas le chemin de la base, sinon la mise à jour automatique est refusée.

L’ancienne installation reste à côté, dans `cafe-latte.backup-v…`, avec ses secrets. En cas de problème, arrêtez le carnet, mettez le dossier `cafe-latte` de côté, renommez la sauvegarde en `cafe-latte`, puis redémarrez. Les saisies faites depuis la mise à jour restent dans le dossier mis de côté. Supprimez les anciennes copies selon votre politique de conservation.

## Installer avec Docker Compose

### Installer

```sh
git clone https://forge.apps.education.fr/hdelaunay/cafe-latte.git
cd cafe-latte
cp carnet/.env.example carnet/.env
chmod 600 carnet/.env
openssl rand -hex 32
```

Copiez la valeur générée dans `CAFELATTE_SECRET` dans `carnet/.env`, puis [configurez la messagerie et l’exploitant](#configurer-linstance). Pour installer une version précise, ajoutez `--branch vX.Y.Z` à `git clone` en reprenant le tag de la publication (`carnet-vX.Y.Z` jusqu’à la version 0.3.0 incluse).

### Démarrer

```sh
docker compose --env-file carnet/.env up -d --build
docker compose --env-file carnet/.env logs -f cafe-latte
```

Le service redémarre automatiquement et écoute sur `127.0.0.1:3000`. Compose règle `CAFELATTE_TRUSTED_PROXIES=1` pour le reverse proxy local. La base se trouve dans `/app/data/cafe-latte.sqlite`, et les documents dans `/app/data/files`, sur le volume nommé `carnet` déclaré dans [`compose.yaml`](../compose.yaml).

Il reste à [configurer le reverse proxy](#configurer-le-reverse-proxy).

### Sauvegarder et mettre à jour

Arrêtez le service avec `docker compose stop`, puis copiez tout le contenu du volume `carnet` avec `carnet/.env`. Pour la mise à jour, récupérez les nouvelles sources (`git pull` ou nouvelle étiquette), puis relancez `docker compose --env-file carnet/.env up -d --build`. Les migrations s’appliquent au démarrage.

## Installer depuis les sources

### Installer

Récupérez le dépôt et préparez la configuration [comme pour Docker Compose](#installer-avec-docker-compose). Ensuite, dans `carnet/.env`, indiquez un emplacement persistant pour la base, accessible en écriture au compte qui fera tourner le service :

```dotenv
CAFELATTE_SQLITE_PATH=/srv/cafe-latte/data/carnet.sqlite
CAFELATTE_TRUSTED_PROXIES=1
```

`CAFELATTE_TRUSTED_PROXIES` indique le nombre de reverse proxys placés devant le carnet. Ce nombre lui permet d’utiliser l’adresse du visiteur transmise dans `X-Forwarded-For`, pour limiter les demandes de code par visiteur plutôt que pour tout le proxy. [Configurez ensuite la messagerie et l’exploitant](#configurer-linstance), puis compilez :

```sh
pnpm install --frozen-lockfile
pnpm build:carnet
```

### Démarrer

Pour un premier essai, lancez `HOST=127.0.0.1 PORT=3000 pnpm start` depuis la racine du dépôt. Le serveur charge `carnet/.env` et crée la base au premier démarrage. Pour un fonctionnement durable, créez un service systemd, par exemple `/etc/systemd/system/cafe-latte.service`, en adaptant le compte et les chemins :

```ini
[Unit]
Description=Café Latte (carnet)
After=network-online.target
Wants=network-online.target

[Service]
User=carnet
WorkingDirectory=/srv/cafe-latte/carnet
Environment=HOST=127.0.0.1 PORT=3000
ExecStart=/usr/bin/node --env-file=.env .output/server/index.mjs
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

Activez-le avec `sudo systemctl enable --now cafe-latte`.

Il reste à [configurer le reverse proxy](#configurer-le-reverse-proxy).

### Sauvegarder et mettre à jour

Sauvegardez `carnet/.env`, la base et le dossier `files` placé à côté d’elle. Avec la commande `.backup` de l’outil `sqlite3`, la copie de la base reste cohérente même pendant que le carnet fonctionne. Depuis un répertoire de sauvegarde privé :

```sh
sqlite3 /srv/cafe-latte/data/carnet.sqlite ".backup 'carnet-sauvegarde.sqlite'"
cp -a /srv/cafe-latte/data/files ./files
```

Copiez le dossier après la base. Si un document est déposé entre les deux copies, il est simplement ignoré à la restauration, car aucune fiche de la base ne le cite.

Pour mettre à jour, faites une sauvegarde, récupérez les nouvelles sources, relancez `pnpm install --frozen-lockfile` et `pnpm build:carnet`, puis redémarrez le service.

## Configurer le reverse proxy

Le carnet écoute seulement en local, sur `127.0.0.1:3000`. Un reverse proxy HTTPS le rend accessible depuis votre domaine. Avec [Caddy](https://caddyserver.com) sur la même machine, ce bloc suffit, et le certificat est obtenu automatiquement :

```caddyfile
carnet.exemple.fr {
    reverse_proxy 127.0.0.1:3000
}
```

Avec un autre proxy (nginx, Apache…), transmettez l’en-tête `X-Forwarded-For` et gardez `CAFELATTE_TRUSTED_PROXIES` égal au nombre de proxys traversés.

## Déployer sur Cloudflare Workers

Sur Workers, le carnet stocke sa base dans D1 et les documents dans un bucket R2 privé.

1. Récupérez le dépôt et préparez `carnet/.env` [comme pour Docker Compose](#installer-avec-docker-compose). Ce fichier sert à la compilation.
2. Créez la base D1 et le bucket R2 :

   ```sh
   pnpm install --frozen-lockfile
   pnpm exec wrangler d1 create cafe-latte
   pnpm exec wrangler r2 bucket create cafe-latte-fichiers
   ```

3. À la racine du dépôt, créez un `wrangler.jsonc`. Les noms de liaison `ASSETS`, `DATABASE`, `FILES` et `EMAIL` sont imposés. Le déclencheur cron doit reprendre `cleanupCron` (en UTC). Si vous avez réglé `calendar.refreshCron`, ajoutez aussi son expression.

   ```jsonc
   {
     "name": "cafe-latte",
     "main": "carnet/.output/server/index.mjs",
     "compatibility_date": "2026-12-01",
     "compatibility_flags": ["nodejs_compat"],
     "assets": { "directory": "carnet/.output/public", "binding": "ASSETS" },
     "d1_databases": [{
       "binding": "DATABASE",
       "database_name": "cafe-latte",
       "database_id": "<identifiant affiché par wrangler d1 create>",
       "migrations_dir": "carnet/migrations"
     }],
     "r2_buckets": [{ "binding": "FILES", "bucket_name": "cafe-latte-fichiers" }],
     // Uniquement avec CAFELATTE_MAIL_DRIVER=cloudflare.
     "send_email": [{ "name": "EMAIL" }],
     "triggers": { "crons": ["0 * * * *"] },
     "vars": {
       "CAFELATTE_PUBLIC_ORIGIN": "https://carnet.exemple.fr",
       "CAFELATTE_MAIL_DRIVER": "cloudflare",
       "CAFELATTE_MAIL_FROM": "carnet@exemple.fr"
     }
   }
   ```

4. Enregistrez le secret et les clés privées un par un, par exemple `pnpm exec wrangler secret put CAFELATTE_SECRET`. Les paramètres publics vont dans `vars`.
5. Compilez, appliquez les migrations, puis déployez :

   ```sh
   NITRO_PRESET=cloudflare-module pnpm build:carnet
   pnpm db:prepare
   pnpm exec wrangler d1 migrations apply DATABASE --remote
   pnpm exec wrangler deploy
   ```

Sans la liaison `FILES`, les dépôts de documents sont refusés. Pour envoyer les e-mails en SMTP depuis Workers, utilisez une adresse `smtps://`, avec TLS dès la connexion. Pour mettre à jour, récupérez les nouvelles sources, puis reprenez l’étape 5. Pour les sauvegardes, D1 garde un historique restaurable (Time Travel). Vous pouvez aussi exporter la base avec `wrangler d1 export`. Avant de déployer, vous pouvez [essayer le carnet avec D1 en local](README.md#développer-et-tester).

## Configurer l’instance

Le fichier `.env` correspond à `cafe-latte/.env` pour l’archive et à `carnet/.env` pour les autres méthodes. Sur Workers, il s’agit des `vars` et des secrets du Worker. Après chaque modification, redémarrez le service, ou relancez `docker compose --env-file carnet/.env up -d`, ou redéployez le Worker.

### Messagerie et exploitant

Ces réglages sont obligatoires. Voici un exemple avec un relais SMTP :

```dotenv
CAFELATTE_PUBLIC_ORIGIN=https://carnet.exemple.fr
CAFELATTE_MAIL_DRIVER=smtp
CAFELATTE_MAIL_FROM=carnet@exemple.fr
CAFELATTE_SMTP_URL=smtps://utilisateur:mot-de-passe@smtp.exemple.fr:465
CAFELATTE_INSTANCE_OPERATOR=Nom de l’exploitant
CAFELATTE_INSTANCE_CONTACT=contact@exemple.fr
```

L’exploitant et son contact apparaissent dans les conditions d’utilisation et sur la page de confidentialité. Autres transports possibles :

| `CAFELATTE_MAIL_DRIVER` | Paramètres |
| --- | --- |
| `smtp` | `CAFELATTE_MAIL_FROM` et `CAFELATTE_SMTP_URL`. Encodez les caractères réservés de l’identifiant et du mot de passe dans l’URL. |
| `resend` | `CAFELATTE_MAIL_FROM` et `CAFELATTE_RESEND_API_KEY`. |
| `cloudflare` | `CAFELATTE_MAIL_FROM` sur un domaine d’envoi activé, et une liaison `send_email` nommée `EMAIL` (Workers uniquement). |
| `simplemailer-free` ou `simplemailer-template` | `CAFELATTE_SIMPLEMAILER_URL` (répertoire de `send.php`) et `CAFELATTE_SIMPLEMAILER_API_KEY`. Le relais gère l’expéditeur. |
| `auto` (par défaut) | Resend si sa clé est présente, sinon la liaison Cloudflare si elle existe, sinon SMTP. |

Avec SimpleMailer en mode modèle, exportez le message français avec `node carnet/scripts/export-mail-template.ts > code-connexion.fr.json`, puis utilisez ce JSON pour `template.locales.fr` dans le `config.php` du relais. Le message reçoit les paramètres `code` et `minutes`.

### Vérifier la première connexion

1. Ouvrez `/inscription` sur le domaine du carnet, demandez un code à votre adresse et vérifiez que vous le recevez.
2. Connectez-vous et créez une fiche. Connectez-vous ensuite à **la même instance avec la même adresse** depuis un autre navigateur ou depuis un téléphone, et vérifiez que la fiche apparaît.
3. Relisez `/conditions` et `/confidentialite`, qui reprennent l’exploitant, son contact, les prestataires et les durées de conservation configurés.

Si l’inscription est indisponible, ouvrez `/api/instance` et regardez la valeur `emailLogin`. Si elle vaut `false`, vérifiez le secret (au moins 32 caractères) et la configuration de la messagerie. Si elle vaut `true`, le carnet est prêt à envoyer des codes, mais seule la réception d’un code confirme que l’envoi fonctionne vraiment.

### Réserver le carnet à certaines adresses

Par défaut, toute personne qui reçoit un code à son adresse peut ouvrir un compte. Pour réserver le carnet à vous-même ou à vos collègues, listez les adresses complètes, séparées par des virgules :

```dotenv
CAFELATTE_ALLOWED_EMAILS=prof@exemple.fr,collegue@exemple.fr
```

Les majuscules et les espaces autour des adresses sont ignorés. Si une personne utilise plusieurs alias, chacun doit figurer dans la liste. Une liste vide ouvre à nouveau le carnet à toutes les adresses. Une adresse retirée de la liste ne reçoit plus de codes et perd son accès dès sa requête suivante, même si une session est déjà ouverte. Ses fiches et les copies déjà présentes sur ses appareils sont conservées.

### Protéger la demande de code

Cette protection est facultative. Créez un widget **Managed** pour le nom d’hôte du carnet dans [Cloudflare Turnstile](https://dash.cloudflare.com/?to=/:account/turnstile). Turnstile fonctionne même si le carnet est hébergé ailleurs que chez Cloudflare. Renseignez ensuite `CAFELATTE_TURNSTILE_SITE_KEY` et la clé secrète `CAFELATTE_TURNSTILE_SECRET_KEY`. Laissez les deux valeurs vides pour désactiver la protection.

## Options avancées

Le [modèle d’environnement](.env.example) liste toutes les variables. Si vous compilez le carnet vous-même, vous pouvez aussi fixer les réglages dans la [configuration TypeScript](cafe-latte.config.ts). Une valeur explicite dans ce fichier l’emporte sur la variable d’environnement correspondante. Sinon, le carnet applique sa valeur par défaut. Gardez les secrets dans l’environnement du serveur. Les champs, leurs unités et leurs valeurs par défaut sont décrits dans [server/config.ts](server/config.ts).

### Permettre les abonnements au calendrier

Le [lien privé](README.md#ajouter-des-événements-à-son-calendrier) doit être joignable par le lecteur de calendrier, parfois depuis les serveurs de son fournisseur. Configurez `CAFELATTE_PUBLIC_ORIGIN` avec l’adresse HTTPS publique du carnet. Une instance accessible uniquement sur votre réseau local ne sera pas joignable depuis un service distant.

Le lecteur interroge `/api/calendar.ics` avec une clé privée dans la chaîne de requête. Transmettez cette chaîne au carnet, excluez-la des journaux du proxy et ne mettez pas cette route en cache partagé. Le lien donne un accès en lecture seule aux types de fiches choisis. Le retirer dans « Mon compte », supprimer le compte ou changer `CAFELATTE_SECRET` invalide l’ancienne adresse. Après un changement de clé serveur, copiez la nouvelle adresse depuis le carnet.

### Tâches planifiées

Les horaires des tâches sont fixés **à la compilation**. Avec les sources ou Workers, réglez-les dans `carnet/.env` avant `pnpm build:carnet`. Avec Compose, réglez-les dans `cafe-latte.config.ts`, car `carnet/.env` n’est pas lu pendant la construction de l’image. Avec l’archive, ces horaires ne sont pas modifiables.

- **Nettoyage** (`db:cleanup`, `CAFELATTE_CLEANUP_CRON`, toutes les heures par défaut) : supprime les codes, sessions, compteurs de demandes et vérifications de PIN expirés. Supprime aussi les fichiers inutilisés après `CAFELATTE_UNUSED_FILE_HOURS` heures. Avec Node, la tâche tourne tant que le processus fonctionne.
- **Actualisation des emplois du temps** (`calendar:refresh`, `CAFELATTE_CALENDAR_REFRESH_CRON`, désactivée par défaut) : actualise les calendriers même quand le carnet est fermé. Avec `*/5 * * * *`, chaque passage traite jusqu’à 24 calendriers arrivés à échéance, trois à la fois, et s’interrompt si PRONOTE limite les connexions. `CAFELATTE_CALENDAR_REFRESH_MINUTES` fixe le délai entre deux actualisations d’un même calendrier (60 minutes par défaut).

Avec l’archive, ou si vous préférez un planificateur externe, créez un secret dédié `CAFELATTE_CALENDAR_CRON_SECRET` d’au moins 32 caractères. Faites ensuite exécuter cette commande chaque minute, avec les deux variables dans son environnement :

```sh
curl --fail --silent --show-error -X POST "$CAFELATTE_PUBLIC_ORIGIN/api/maintenance/calendar" \
  -H "Authorization: Bearer $CAFELATTE_CALENDAR_CRON_SECRET" -H 'Content-Type: application/json' -d '{}'
```

### Passage à la rentrée

Chaque année, le nettoyage efface les séances, réunions, conseils et tâches datées terminés avant le 30 août à 0 h, dans le fuseau horaire de l’agenda (`CAFELATTE_CALENDAR_TIMEZONE`). Sont conservés : les fichiers encore utilisés dans « Mes séances », les niveaux, les chapitres, les notes, les liens et les écrans. Du 1er juin au 29 août, le carnet invite les enseignants à sauvegarder leurs données. Pour garder tout l’historique, réglez `CAFELATTE_ANNUAL_RESET=false`.

### Relier un établissement

Les enseignants peuvent utiliser le carnet avec les portails déjà pris en charge. Pour ajouter un domaine PRONOTE, renseignez `CAFELATTE_PRONOTE_HOSTS`. Pour ajouter un ENT, renseignez `CAFELATTE_PRONOTE_ENT_PORTALS` avec un objet JSON qui associe le nom du portail à son adresse HTTPS. `CAFELATTE_PRONOTE_DEFAULT_PORTAL` présélectionne un portail dans le formulaire de connexion. Les portails déjà connus figurent dans le [catalogue des ENT](shared/ent-portals.ts), et le [parcours professeur](README.md#relier-pronote-et-publier-une-séance) décrit la liaison côté enseignant.

### Confidentialité et registre

Pour renseigner la page **Confidentialité**, indiquez dans `CAFELATTE_INSTANCE_PRIVACY_PROVIDERS` votre hébergeur, votre service de messagerie et vos autres prestataires, avec leurs lieux de traitement. Indiquez dans `CAFELATTE_INSTANCE_PRIVACY_RETENTION` les durées réelles de conservation des journaux, des sauvegardes et, le cas échéant, des justificatifs de facturation. Si vous activez Sentry avec `CAFELATTE_SENTRY_DSN`, ajoutez ce prestataire et la durée de conservation des rapports.

Pour tenir le [registre des traitements](https://www.cnil.fr/fr/RGPD-le-registre-des-activites-de-traitement) de votre instance (la CNIL en propose un modèle), distinguez quatre catégories de données : les adresses e-mail et les sessions, les fiches pédagogiques et leurs fichiers, les liaisons PRONOTE, et les données d’abonnement s’il y en a. Pour chacune, notez les destinataires, les durées de conservation et la procédure d’effacement, sauvegardes comprises. Si l’instance est partagée avec un établissement, convenez avec lui des accès autorisés, notamment pour la liaison PRONOTE, dans le respect des [conditions d’Index Éducation](https://www.index-education.com/fr/conditions-generales-de-vente.php). Pour transférer les fiches d’un enseignant vers une autre instance, le carnet propose un [export depuis Mon compte](README.md#emporter-son-carnet).

### Proposer un abonnement

Gardez `CAFELATTE_BILLING_MODE=free` pour une instance gratuite. Pour proposer un abonnement, utilisez un projet RevenueCat dédié à votre instance.

1. Créez une configuration [**RevenueCat Billing**](https://www.revenuecat.com/docs/web/overview) pour le web et connectez votre compte Stripe. Créez le produit récurrent, un droit d’accès et une offre courante. Associez le produit au droit et au package mensuel (`$rc_monthly`).
2. Passez `CAFELATTE_BILLING_MODE` à `revenuecat`. Renseignez `CAFELATTE_REVENUECAT_PROJECT_ID` et la clé web publique (`CAFELATTE_REVENUECAT_WEB_KEY`). Renseignez aussi le droit d’accès (`CAFELATTE_REVENUECAT_ENTITLEMENT`, `carnet` par défaut) et la clé serveur v2 (`CAFELATTE_REVENUECAT_SECRET_KEY`), avec la permission de lire les abonnements (`customer_information:subscriptions:read`).
3. Sur une instance de test, réglez `CAFELATTE_REVENUECAT_ENVIRONMENT=sandbox` avec une clé web de test. Vérifiez l’achat, la synchronisation sur un autre appareil, puis la résiliation et l’expiration. En production, utilisez la clé web de production et l’environnement `production`.

Pour proposer aussi un paiement annuel, créez un second produit renouvelé chaque année, associez-le au même droit d’accès et ajoutez-le au package annuel (`$rc_annual`) de l’offre courante. Renseignez ensuite `CAFELATTE_BILLING_ANNUAL_PRICE` avec le montant annuel complet et sa devise, par exemple `24 €`. Laissez ce champ vide pour ne proposer que le paiement mensuel sur le web.

Pour offrir la synchronisation à certains comptes, par exemple le vôtre ou ceux de collègues, listez leurs adresses complètes :

```dotenv
CAFELATTE_BILLING_EXEMPT_EMAILS=prof@exemple.fr,collegue@exemple.fr
```

Si vous limitez aussi les connexions avec `CAFELATTE_ALLOWED_EMAILS`, chaque compte doit figurer dans les deux listes. Une fois l’adresse vérifiée par un code, la rubrique **Abonnement** affiche « Accès offert par cette instance ». Si vous retirez une adresse, la vérification habituelle de l’abonnement s’applique de nouveau. Une personne qui avait déjà souscrit peut résilier le renouvellement depuis « Mon compte ».

### Ajouter une vitrine

Pour présenter votre instance, [publiez la vitrine statique](../vitrine/README.md) et renseignez son adresse dans `CAFELATTE_SITE_ORIGIN` avant de compiler le carnet. Les menus mèneront alors aux fonctionnalités, aux tarifs et à la FAQ. Laissez cette variable vide pour un carnet autonome, qui affiche **À propos** à la place.
