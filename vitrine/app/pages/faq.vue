<script setup lang="ts">
import { NuxtLink } from '#components'
import Accordion from 'openvue/accordion'
import AccordionPanel from 'openvue/accordionpanel'
import AccordionHeader from 'openvue/accordionheader'
import AccordionContent from 'openvue/accordioncontent'
import { ArrowRight, ChevronDown, Search } from '@lucide/vue'

const carnetLinks = useCarnetLinks()

interface Question {
  id: string
  q: string
  a: string[]
  link?: {
    to: string
    label: string
    external?: boolean
    newTab?: boolean
  }
}
const groups: {
  title: string
  questions: Question[]
}[] = [
  {
    title: 'Commencer',
    questions: [
      {
        id: 'local-ou-compte',
        q: 'Faut-il créer un compte ?',
        a: [
          'Non. Le carnet local s’ouvre sans compte et conserve tout dans le navigateur. Il convient pour essayer Café Latte ou pour un ordinateur personnel.',
          'Un compte devient utile pour retrouver le même carnet sur plusieurs appareils, suivre vos cours dans un autre calendrier et relier votre compte professeur PRONOTE.'
        ],
        link: {
          to: '/tarifs',
          label: 'Comparer les formules'
        }
      },
      {
        id: 'connexion',
        q: 'Comment se connecter en salle de classe ?',
        a: [
          'Saisissez votre adresse e-mail puis le code à six chiffres reçu. Sa durée de validité figure dans le message. Chaque code permet une seule connexion.',
          'Quittez votre session avant de laisser un poste partagé.'
        ],
        link: {
          to: carnetLinks.privacy + '#durees',
          external: true,
          label: 'Durées des codes et des sessions'
        }
      },
      {
        id: 'local',
        q: 'Où sont conservées les données du carnet local ?',
        a: [
          'Dans le stockage de ce navigateur, sur cet appareil. Les autres personnes qui utilisent le même profil de navigateur peuvent ouvrir le carnet local. Effacer les données du navigateur efface aussi son contenu.',
          'Un compte synchronisé possède un carnet distinct. Passer de l’un à l’autre ne transfère pas les fiches.'
        ]
      },
      {
        id: 'hors-ligne-web',
        q: 'Puis-je rouvrir le carnet local sans connexion ?',
        a: [
          'Oui. Lors de la première ouverture en ligne, attendez la mention « Disponible hors ligne » sous « Carnet local ». Vous pourrez ensuite rouvrir le carnet et préparer vos séances dans le même navigateur, même sans réseau.',
          'La synchronisation du compte et les échanges avec PRONOTE nécessitent une connexion. Si le navigateur supprime les fichiers de l’application, ouvrez à nouveau le carnet en ligne.'
        ]
      },
      {
        id: 'code',
        q: 'Que faire si le code de connexion n’arrive pas ?',
        a: [
          'Vérifiez le dossier des indésirables et l’orthographe de l’adresse. Un nouveau code peut être demandé après une minute ; le nombre de demandes est limité pour éviter les abus.',
          'Si aucun e-mail n’arrive, l’envoi n’est peut-être pas encore configuré : contactez l’administrateur du carnet.'
        ]
      }
    ]
  },
  {
    title: 'PRONOTE',
    questions: [
      {
        id: 'sans-pronote',
        q: 'Puis-je utiliser le carnet sans relier PRONOTE ?',
        a: [
          'Oui. Ajoutez vos cours et réunions dans l’agenda, préparez les séances, projetez vos consignes et exportez le jour ou la semaine en PDF. Ces outils fonctionnent aussi dans le carnet local gratuit.',
          'La liaison facultative utilise votre compte professeur. Si l’établissement en restreint l’accès ou si PRONOTE change son fonctionnement, les échanges peuvent être interrompus. Les fiches déjà importées restent dans votre agenda.'
        ]
      },
      {
        id: 'pronote',
        q: 'Que peut-on échanger avec PRONOTE ?',
        a: [
          'Café Latte importe l’emploi du temps (cours et conseils de classe) et lit le cahier de textes : contenu des séances, devoirs avec leur échéance et documents joints.',
          'Dans une séance importée, comparez votre préparation avec PRONOTE. Un compte professeur relié peut publier les contenus avec leurs documents ou les devoirs avec leurs échéances. Café Latte relit le cahier pour confirmer l’envoi.'
        ]
      },
      {
        id: 'ical',
        q: 'Quelle différence entre un fichier iCal et un abonnement ?',
        a: [
          'Un fichier importé est lu une fois, y compris dans le carnet local. Un abonnement, disponible avec un compte, conserve le lien de l’Espace Professeurs (chiffré) et s’actualise à l’ouverture et toutes les quinze minutes pendant l’utilisation.',
          'L’import couvre les 120 derniers jours et les 395 prochains. Un cours qui disparaît du flux reste consultable, avec une indication à vérifier.'
        ]
      },
      {
        id: 'liaison',
        q: 'Comment relier mon compte professeur ?',
        a: [
          'Dans la rubrique PRONOTE du carnet, choisissez « QR code » pour scanner ou importer le QR d’ajout de compte de votre Espace Professeurs. Saisissez le code à quatre chiffres choisi lors de sa génération, puis votre PIN si PRONOTE le demande.',
          'Si votre établissement autorise la connexion directe, choisissez « Identifiant PRONOTE ». Indiquez le code UAI de l’établissement ou l’adresse de son Espace Professeurs, puis saisissez vos identifiants PRONOTE.'
        ]
      },
      {
        id: 'ent',
        q: 'Comment faire si mon établissement passe par un ENT ?',
        a: [
          'Sur ordinateur comme sur téléphone, choisissez « QR code », puis ouvrez « Où trouver mon QR code ? ». Vous pouvez y sélectionner votre ENT ou ouvrir votre portail habituel dans votre navigateur.',
          'Identifiez-vous sur votre ENT et ouvrez PRONOTE. Dans l’Espace Professeurs, générez le QR d’ajout de compte mobile, puis revenez le scanner ou l’importer dans Café Latte avec son code à quatre chiffres.'
        ]
      },
      {
        id: 'mot-de-passe',
        q: 'Café Latte garde-t-il mon mot de passe PRONOTE ?',
        a: [
          'Avec la connexion directe, votre identifiant et votre mot de passe transitent par le serveur Café Latte pour ouvrir la session professeur. Pour les échanges suivants, le serveur conserve sous forme chiffrée le jeton délivré par PRONOTE. Avec un ENT, vous saisissez le mot de passe sur le site de l’ENT.',
          'Dissocier l’établissement supprime ce jeton.'
        ]
      },
      {
        id: 'etablissements',
        q: 'Puis-je relier plusieurs établissements ?',
        a: [
          'Ajoutez chaque établissement depuis la rubrique PRONOTE. Chaque cours garde son établissement, et l’agenda peut être filtré par établissement et par classe.'
        ]
      },
      {
        id: 'conflits',
        q: 'Que se passe-t-il si je modifie une séance dans PRONOTE et dans Café Latte ?',
        a: [
          'Café Latte retient la dernière version commune. Si seul PRONOTE a changé, la fiche est mise à jour ; si seule votre préparation a changé, l’envoi vous est proposé après comparaison.',
          'Si les deux ont changé, les deux versions sont présentées côte à côte et vous choisissez celle à garder. Aucun texte n’est remplacé sans votre accord.'
        ]
      },
      {
        id: 'envoi',
        q: 'Que peut-on reporter dans PRONOTE ?',
        a: [
          'Pour une séance modifiable, vous pouvez publier les blocs de contenu, leurs documents et les devoirs de la classe avec leurs échéances. Les types de contenu proposés sont ceux de votre établissement.',
          'Les notes de préparation restent dans Café Latte. Pour les cahiers verrouillés, les devoirs ciblés ou les évaluations liées, consultez votre Espace Professeurs.'
        ]
      }
    ]
  },
  {
    title: 'En classe',
    questions: [
      {
        id: 'projection',
        q: 'Que voient les élèves pendant une projection ?',
        a: [
          'Uniquement les modules de l’écran choisi : horloge, minuteur, chronomètre, compte à rebours, consigne, étapes, QR code, niveau de voix, tirage au sort ou groupes. Le fond peut être uni ou illustré par Bing, la NASA ou le Metropolitan Museum of Art.',
          'Le module « Prochaine séance » montre le titre, le contenu et le travail à faire de la séance en cours ou, entre deux cours, de la prochaine séance de la journée. Le reste de votre agenda et vos notes ne s’affichent pas.',
          'Préparez plusieurs écrans et enregistrez-les pour les séances suivantes.'
        ]
      },
      {
        id: 'liens',
        q: 'Comment garder mes ressources à portée de main ?',
        a: [
          'Dans Mes liens, donnez un nom et une adresse à un dossier, un manuel numérique ou un site. Avec un compte, la liste est partagée entre le téléphone et le web.'
        ]
      },
      {
        id: 'pdf',
        q: 'Puis-je imprimer ma journée ou ma semaine ?',
        a: [
          'Oui. Dans l’agenda, l’export PDF reprend la vue jour ou semaine, pratique pour un remplacement ou une réunion d’équipe.'
        ]
      },
      {
        id: 'eleves',
        q: 'Puis-je noter des informations sur mes élèves ?',
        a: [
          'Café Latte est conçu pour préparer les cours, pas pour suivre les élèves. Évitez d’y saisir des informations sensibles (santé, situation familiale, appréciations nominatives) : ces données relèvent des outils de l’établissement.'
        ],
        link: {
          to: carnetLinks.terms,
          external: true,
          label: 'Lire les conditions d’utilisation'
        }
      }
    ]
  },
  {
    title: 'Sur téléphone',
    questions: [
      {
        id: 'telecharger-application',
        q: 'Comment installer Café Latte sur Android ou iPhone ?',
        a: [
          'Ouvrez le carnet dans le navigateur de votre téléphone. Dans Mon compte, touchez « Installer Café Latte » si le bouton apparaît.',
          'Sur iPhone, dans Safari, choisissez « Partager », puis « Sur l’écran d’accueil ». Sur Android, cherchez « Ajouter à l’écran d’accueil » dans le menu du navigateur.',
          'Pour retrouver vos fiches, connectez-vous à la même adresse de carnet avec le même compte que sur votre ordinateur.'
        ]
      },
      {
        id: 'mobile',
        q: 'Puis-je travailler hors ligne sur téléphone ?',
        a: [
          'Oui, avec le carnet local. Ouvrez-le une première fois en ligne et attendez la mention « Disponible hors ligne » dans le menu. Vos fiches restent dans ce navigateur, sur cet appareil. Pensez à les sauvegarder.',
          'Le carnet synchronisé nécessite une connexion, même après installation.'
        ]
      },
      {
        id: 'deux-appareils',
        q: 'Que se passe-t-il si je modifie la même fiche sur deux appareils ?',
        a: [
          'Si une fiche a changé depuis son ouverture, Café Latte vous prévient avant de remplacer la version enregistrée. Vérifiez la dernière version et reprenez vos modifications avant de les enregistrer.'
        ]
      },
      {
        id: 'calendrier-prive',
        q: 'Comment suivre mon agenda dans un autre calendrier ?',
        a: [
          'Avec un carnet synchronisé, ouvrez Mon compte → Abonnement au calendrier. Cochez les catégories souhaitées et créez un lien privé. Touchez « S’abonner » pour ouvrir votre application de calendrier. Si rien ne s’ouvre, copiez le lien et ajoutez un abonnement par URL dans votre calendrier.',
          'Les modifications se font dans Café Latte. Le calendrier externe décide quand les récupérer. Le lien donne accès aux horaires, titres, classes, lieux et rappels des fiches visibles sélectionnées. Gardez-le confidentiel. Vous pouvez le révoquer dans Mon compte.',
          'Pour un seul événement, même avec le carnet local, ouvrez « Calendrier et rappel » dans la fiche et ajoutez-la à votre calendrier. Ouvrez le fichier .ics téléchargé pour importer cette copie. Elle ne suivra pas les changements.'
        ]
      },
      {
        id: 'rappels',
        q: 'Comment fonctionnent les rappels ?',
        a: [
          'Dans « Calendrier et rappel », choisissez le délai et enregistrez la fiche. Le rappel accompagne le fichier .ics et l’abonnement au calendrier.',
          'Les notifications dépendent de votre calendrier. Vérifiez ses réglages et ses autorisations, car certaines applications ignorent les rappels importés.'
        ]
      }
    ]
  },
  {
    title: 'Compte et données',
    questions: [
      {
        id: 'abonnement',
        q: 'Comment fonctionne l’abonnement ?',
        a: [
          'Le carnet local est gratuit puisque les fiches sont stockées sur votre appareil. L’abonnement au carnet synchronisé contribue aux frais de serveur, de stockage et d’envoi des codes par e-mail. Vous pouvez aussi installer gratuitement le logiciel sur votre propre serveur.',
          'La page Tarifs indique la formule proposée. Si elle est payante, le formulaire de souscription affiche le montant et la périodicité avant validation. Vous pouvez ensuite gérer l’abonnement depuis Mon compte.'
        ],
        link: {
          to: '/tarifs',
          label: 'Voir les tarifs'
        }
      },
      {
        id: 'donnees',
        q: 'Quelles données sont conservées sur le serveur ?',
        a: [
          'Votre adresse e-mail, vos fiches, les fichiers joints et, si vous reliez PRONOTE, le lien d’abonnement et le jeton d’appareil chiffrés. Il n’y a ni publicité ni mesure d’audience.'
        ],
        link: {
          to: carnetLinks.privacy,
          external: true,
          label: 'Lire la politique de confidentialité'
        }
      },
      {
        id: 'suppression',
        q: 'Comment supprimer mes données ?',
        a: [
          'Vous pouvez supprimer chaque fiche et dissocier vos établissements PRONOTE depuis le carnet. Pour supprimer entièrement votre compte, contactez l’administrateur du carnet.',
          'Pour le carnet local, effacez les données du site dans les réglages du navigateur.'
        ]
      }
    ]
  },
  {
    title: 'Auto-hébergement',
    questions: [
      {
        id: 'auto-hebergement',
        q: 'Comment auto-héberger Café Latte ?',
        a: [
          'Le guide du carnet explique comment installer Café Latte avec Docker ou Node, configurer les codes de connexion par e-mail et sauvegarder la base et les documents déposés. L’auto-hébergement est gratuit.'
        ],
        link: {
          to: sourceCode.url + '/-/blob/main/carnet/AUTO-HEBERGEMENT.md',
          label: 'Auto-héberger le carnet',
          newTab: true
        }
      },
      {
        id: 'prerequis',
        q: 'De quoi a-t-on besoin ?',
        a: [
          'Prévoyez un hébergement avec HTTPS, un stockage persistant pour les fiches et les documents, et un service d’envoi d’e-mails pour les codes de connexion.'
        ]
      },
      {
        id: 'licence',
        q: 'Sous quelle licence est publié Café Latte ?',
        a: [
          'Le code est publié sous licence MIT : vous pouvez l’utiliser, le modifier et le redistribuer librement. Le connecteur PRONOTE s’appuie sur Pawnote LTS, sous licence GPL, dont les conditions s’appliquent aussi aux distributions qui l’embarquent.'
        ]
      }
    ]
  }
]
const route = useRoute()
const expanded = ref<string[]>([])
const search = ref('')
const fold = (text: string) =>
  text
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase()
const visible = computed(() => {
  const words = fold(search.value).split(/\s+/).filter(Boolean)
  if (!words.length) {
    return groups
  }
  return groups
    .map(g => ({
      ...g,
      questions: g.questions.filter((q) => {
        const text = fold([g.title, q.q, ...q.a].join(' '))
        return words.every(word => text.includes(word))
      })
    }))
    .filter(g => g.questions.length)
})
const allIds = computed(() => visible.value.flatMap(g => g.questions.map(q => q.id)))
const allOpen = computed(() => allIds.value.length > 0 && allIds.value.every(id => expanded.value.includes(id)))
function toggleAll() {
  expanded.value = allOpen.value ? [] : [...allIds.value]
}
function openHash(hash: string) {
  const id = hash.slice(1)
  if (id && groups.some(g => g.questions.some(q => q.id === id)) && !expanded.value.includes(id)) {
    expanded.value.push(id)
  }
}
watch(() => route.hash, openHash, { immediate: true })
usePublicPageSeo({
  title: 'Questions fréquentes · Café Latte',
  description:
    'Les réponses aux questions sur les comptes, PRONOTE, la projection, le carnet sur téléphone, les données et l’auto-hébergement de Café Latte.'
})
</script>

<template>
  <PublicFrame>
    <div class="public-width interior faq-page">
      <header class="public-intro">
        <h1>Questions fréquentes</h1>
        <p>Du premier code de connexion à la projection d’une consigne en classe.</p>
      </header>
      <div class="faq-tools">
        <label class="faq-search">
          <Search
            :size="18"
            aria-hidden="true"
          />
          <span class="sr-only">Rechercher une question</span>
          <InputText
            v-model="search"
            type="search"
            placeholder="Rechercher : ENT, rappels, hors ligne…"
          />
        </label>
        <Button
          type="button"
          variant="link"
          :disabled="!allIds.length"
          @click="toggleAll"
        >
          {{ allOpen ? 'Tout replier' : 'Tout déplier' }}
        </Button>
      </div>
      <nav
        v-if="!search"
        class="faq-index"
        aria-label="Rubriques"
      >
        <a
          v-for="g in groups"
          :key="g.title"
          :href="'#' + g.questions[0]!.id"
          @click="openHash('#' + g.questions[0]!.id)"
        >{{ g.title }}</a>
      </nav>
      <p
        v-if="!visible.length"
        class="faq-empty"
        role="status"
      >
        Aucune question ne correspond à « {{ search }} ».
      </p>
      <section
        v-for="g in visible"
        :key="g.title"
        class="faq-group"
      >
        <h2>{{ g.title }}</h2>
        <Accordion
          v-model:value="expanded"
          multiple
        >
          <AccordionPanel
            v-for="q in g.questions"
            :id="q.id"
            :key="q.id"
            as="article"
            :value="q.id"
          >
            <h3>
              <AccordionHeader>
                {{ q.q }}
                <template #toggleicon>
                  <ChevronDown
                    :size="20"
                    class="faq-chevron"
                    aria-hidden="true"
                  />
                </template>
              </AccordionHeader>
            </h3>
            <AccordionContent>
              <p
                v-for="(paragraph, index) in q.a"
                :key="index"
              >
                {{ paragraph }}
              </p>
              <Button
                v-if="q.link"
                :to="q.link.to"
                :external="q.link.external"
                :target="q.link.newTab ? '_blank' : undefined"
                :as="NuxtLink"
                variant="link"
              >
                {{ q.link.label }}<ArrowRight :size="15" />
              </Button>
            </AccordionContent>
          </AccordionPanel>
        </Accordion>
      </section>
    </div>
  </PublicFrame>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

// The questions, grouped by theme, with a search field and an index of the themes.
.faq-page {
  max-width: 1050px;
}

.faq-group {
  display: grid;
  grid-template-columns: 1fr 2.7fr;
  gap: var(--space-8);
  margin: var(--space-8) 0 45px;

  > h2 {
    padding-top: var(--space-3);
    font-size: var(--text-2xl);
    line-height: 1.08;
    color: var(--espresso);
  }

  :deep([aria-expanded='true'] .faq-chevron) {
    transform: rotate(180deg);
  }
}

.faq-tools {
  display: flex;
  align-items: center;
  gap: var(--space-4);
  flex-wrap: wrap;
}

.faq-search {
  flex: 1;
  min-width: min(100%, 260px);
  max-width: 520px;
  display: flex;
  align-items: center;
  gap: var(--space-2);
  padding: 0 var(--space-4);
  min-height: 46px;
  border: 1px solid var(--line);
  border-radius: var(--radius-md);
  background: var(--page);
  color: var(--muted);

  &:focus-within {
    border-color: var(--roast);
    outline: var(--focus-ring);
  }

  input {
    flex: 1;
    min-width: 0;
    border: 0;
    background: transparent;
    outline: none;
    color: var(--ink);
  }
}

.faq-index {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-2);
  margin-top: var(--space-5);

  a {
    padding: var(--space-2) var(--space-3);
    border: 1px solid var(--line);
    border-radius: var(--radius-pill);
    font-size: var(--text-md);
    font-weight: var(--weight-medium);
    color: var(--ink);
    background: var(--page);
  }

  a:hover {
    border-color: var(--roast);
    color: var(--espresso);
  }
}

.faq-empty {
  margin-top: var(--space-8);
  color: var(--muted);
}

@media (width <= #{$public-compact}) {
  .faq-group {
    grid-template-columns: 1fr;
    gap: var(--space-3);
    margin-block: var(--space-5) var(--space-8);
  }
}
</style>
