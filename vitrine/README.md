# Vitrine

La vitrine présente Café Latte sur trois pages statiques, l’accueil, les tarifs et la FAQ. Le carnet associé assure la connexion, l’inscription, la facturation et les pages légales. Une instance personnelle peut [héberger le carnet seul](../carnet/AUTO-HEBERGEMENT.md).

## Essayer la vitrine

Depuis la racine du dépôt, lancez `pnpm dev:vitrine` après avoir [installé les dépendances](../README.md#essayer-en-local), puis ouvrez la [vitrine locale](http://localhost:3001) sur le port 3001. Pour suivre aussi le parcours d’inscription, lancez `pnpm dev` dans un second terminal. En développement, la vitrine utilise le carnet sur le port 3000.

## Relier la vitrine à un carnet

Copiez [le modèle de configuration](.env.example) dans `vitrine/.env`. Renseignez les adresses avant de générer le site.

| Variable | Exemple | Usage |
| --- | --- | --- |
| `CAFELATTE_SITE_ORIGIN` | `https://www.exemple.fr` | Adresse de la vitrine pour le partage, les liens canoniques et le plan du site. |
| `CAFELATTE_CARNET_ORIGIN` | `https://carnet.exemple.fr` | Adresse du carnet pour les comptes, les mentions légales et la lecture du tarif. |

Pour que la navigation du carnet permette aussi de revenir à la vitrine, renseignez `CAFELATTE_SITE_ORIGIN` dans la configuration du **carnet** avant de le compiler. La page Tarifs lit l’offre de l’instance via `/api/instance`. Avec deux domaines distincts, les liens `/conditions` et `/confidentialite` de la vitrine redirigent vers le carnet.

## Publier les pages

La vitrine et le carnet partagent la [même version de Café Latte](../README.md#publier-une-version-sur-la-forge). Pour les déployer ensemble, utilisez les sources du même tag `vX.Y.Z`. Vous pouvez aussi régénérer la vitrine seule si les adresses de votre instance changent.

Depuis la racine, générez le site et vérifiez le résultat sur le port 3001.

```sh
pnpm build:vitrine
python3 -m http.server 3001 --directory vitrine/.output/public
```

Publiez le contenu de `vitrine/.output/public/` sur votre hébergement statique. L’hébergeur doit servir les fichiers `index.html` dans les sous-dossiers pour que les liens directs vers `/faq/` et `/tarifs/` fonctionnent.

Si les deux applications partagent un domaine, laissez `CAFELATTE_CARNET_ORIGIN` vide. Configurez le reverse proxy pour envoyer `/connexion`, `/inscription`, `/carnet`, `/carnet/**`, `/conditions`, `/confidentialite`, `/api/**` et `/_nuxt/**` au carnet. Servez les pages et les ressources `/_vitrine/` depuis l’hébergement statique.

## Note sur l’utilisation des agents de code

Ce projet a été créé par un humain (moi, [Hugo Delaunay](https://forge.apps.education.fr/hdelaunay)) à l’aide d’agents de code. Malgré cette utilisation de l’IA, cela ne veut pas dire que ce projet est du _slop_ : les lignes sont vérifiées, revues et parfois même écrites à la main !
