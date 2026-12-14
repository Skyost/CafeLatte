# Socle web

La vitrine et le carnet étendent la couche Nuxt `@cafe-latte/web`. Modifiez ce paquet pour changer un élément partagé par les deux interfaces.

| Élément | Fichiers de référence |
| --- | --- |
| Couleurs, espacements, tailles de texte, arrondis et contrôles | [Palette commune](../shared/palette.ts), [styles de base](app/assets/styles/_base.scss) (variables `--space-*`, `--text-*` et `--radius-*`), [points de rupture](app/assets/styles/_breakpoints.scss), [thème OpenVue](openvue.ts) et [typographie](app/assets/styles/_typography.scss) |
| Listes déroulantes, avec ou sans recherche | [LatteSelect.vue](app/components/LatteSelect.vue) |
| Navigation, menu mobile et pied de page | [PublicShell.vue](app/components/PublicShell.vue) et [styles publics](app/assets/styles/_public.scss) |
| Agenda du carnet et aperçu de la vitrine | [Navigation du carnet](app/components/NotebookNavigation.vue), [feuille du jour](app/components/AgendaSheet.vue) et [séances](app/components/AgendaDayTimeline.vue) |
| Logo, icônes et image de partage | [SVG communs](../shared/assets/brand/), [visuels web](public/brand/) et [LatteBrand.vue](app/components/LatteBrand.vue) |
| Favicons de la vitrine et du carnet | [Tasse source](../shared/assets/brand/icon.svg) et [déclaration des icônes](nuxt.config.ts) |
| Liens vers la connexion, l’inscription et les pages légales | [useCarnetLinks.ts](app/composables/useCarnetLinks.ts) |
| Informations de l’instance et offre affichée | [Contrat de l’API](instance.ts), [lecture de l’instance](app/composables/usePublicInstance.ts) et [lecture de l’offre](app/composables/usePublicOffer.ts) |

La navigation publique utilise les pages de découverte de la vitrine quand le carnet y est relié. Sur un carnet autonome, **À propos** ouvre la même fenêtre depuis le menu et le pied de page.

Le carnet fournit les fiches et les actions d’édition aux composants d’agenda. Le [hero de la vitrine](../../vitrine/app/components/public/CarnetPreview.vue) les utilise avec une semaine fictive. Pour faire évoluer le rendu commun, modifiez le composant du socle. La vitrine statique intègre la modification à sa prochaine génération.

Après une modification du socle, lancez `pnpm typecheck` et `pnpm build` à la racine pour vérifier les deux applications, comme dans les [vérifications du dépôt](../../README.md#vérifier-une-modification). Si vous modifiez les SVG de la marque, `node dev/scripts/brand-assets.ts` régénère les visuels dérivés du web et du mobile avec `rsvg-convert`, ImageMagick (`magick`) et le compilateur vectoriel du compagnon (après `flutter pub get` dans `mobile`).

## Note sur l’utilisation des agents de code

Ce projet a été créé par un humain (moi, [Hugo Delaunay](https://forge.apps.education.fr/hdelaunay)) à l’aide d’agents de code. Malgré cette utilisation de l’IA, cela ne veut pas dire que ce projet est du _slop_ : les lignes sont vérifiées, revues et parfois même écrites à la main !
