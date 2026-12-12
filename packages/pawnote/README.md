# Pawnote pour Café Latte

`@cafe-latte/pawnote` est le client TypeScript de PRONOTE qu’utilise le serveur du [carnet](../../carnet/README.md). C’est un paquet privé du workspace pnpm. Les imports pointent directement vers les sources TypeScript. L’installation du dépôt suffit pour le développer et le tester.

## Origine et licence

Ce fork reprend les sources et les tests de [Pawnote LTS de BlocksHub](https://github.com/BlocksHub/Pawnote-LTS/tree/0fa8665fe9618d93b47e9eafed1905f3ae571ae1), issu du projet Pawnote de la Papillon Team et de LiterateInk. Le paquet et ses modifications sont sous [licence GPL-3.0-or-later](LICENSE.md).

La base importée le 12 décembre 2026 correspond au champ `gitHead` de [`@blockshub/pawnote-lts@1.6.4`](https://www.npmjs.com/package/@blockshub/pawnote-lts/v/1.6.4). Le manifeste du commit indique encore 1.6.3. Pour examiner les changements en amont, comparez les sources à partir de `0fa8665fe9618d93b47e9eafed1905f3ae571ae1` dans le dépôt de BlocksHub.

Les sources gardent la mise en forme de Pawnote LTS afin que le diff avec l’amont reste lisible. Le paquet a sa propre configuration ESLint, avec les règles de l’amont, et le lint du monorepo l’ignore. Les fichiers d’origine ne changent que sur ces points :

- Node exécute les sources sans compilation. Les imports passent donc de l’alias `~/` à des chemins relatifs en `.ts`, et les imports de types sont marqués `type`. L’énumération `LoginKind` et les propriétés déclarées dans les constructeurs sont réécrites en syntaxe effaçable.
- La connexion peut finir dans la session qui a demandé un PIN, et `session.onRefresh` enregistre le jeton renouvelé avant le chargement du profil.
- L’emploi du temps reconnaît les classes entières. Sa requête brute est exportée, et la grille de vie scolaire est lue.
- `TabLocation` connaît les onglets du cahier et du planning des professeurs.

Les extensions pour les enseignants sont regroupées dans [src/teacher](src/teacher). Les tests de l’amont sont dans [tests](tests) et tournent avec `node:test` plutôt qu’avec Bun.

## Utilisation

Le point d’entrée [src/index.ts](src/index.ts) expose l’API de Pawnote et les opérations pour l’Espace Professeurs. Avec une session professeur déjà ouverte, on peut lire les cours et le cahier de la semaine.

```ts
import { teacherTimetableFromWeek, teacherLessonJournal, type SessionHandle } from "@cafe-latte/pawnote";

async function readFirstLesson(session: SessionHandle, week: number) {
  const timetable = await teacherTimetableFromWeek(session, week);
  const course = timetable.classes.find((entry) => entry.is === "lesson" && !entry.canceled);
  if (course?.is === "lesson") {
    return teacherLessonJournal(session, course, week);
  }
}
```

- `session.onRefresh` permet d’enregistrer un jeton renouvelé avant le chargement du profil. `finishDeviceLogin` reprend la session qui a demandé un PIN.
- `teacherPlanningJournal` lit le planning hebdomadaire si le compte y a accès. Avant une écriture, relisez la séance avec `teacherLessonJournal`. Le planning peut provenir du cache.
- `@cafe-latte/pawnote/journal` fournit les fonctions de décodage du cahier sans charger le client réseau.
- Les requêtes de saisie, de bibliothèque, de pièces jointes et d’export iCal sont dans [requests.ts](src/teacher/requests.ts). `teacherLibraryRows` renvoie la bibliothèque brute de la séance. Le carnet choisit les documents qu’il accepte, puis les décode avec `decodeAttachment`.

Le carnet gère les données locales, le stockage des jetons, les brouillons, la résolution des conflits et les décisions de publication. Le paquet ne dépend ni de Nuxt ni de la base du carnet.

## Vérification

Depuis la racine du dépôt, après `pnpm install --frozen-lockfile`, lancez les tests du paquet sans compte PRONOTE.

```sh
pnpm --filter @cafe-latte/pawnote lint
pnpm --filter @cafe-latte/pawnote typecheck
pnpm --filter @cafe-latte/pawnote test
```

Pour vérifier aussi l’intégration serveur, lancez `pnpm build:carnet` puis `pnpm test:carnet`. Les tests du carnet simulent un portail professeur local.
