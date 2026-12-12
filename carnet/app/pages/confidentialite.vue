<script setup lang="ts">
import { durationLabel, rememberedWebSessionDays } from '@cafe-latte/web/instance'

const { data: instance, error, refresh } = usePublicInstance()
const durations = computed(() => instance.value?.durations)
const rememberDays = computed(() => rememberedWebSessionDays(durations.value))
usePublicPageSeo({
  title: 'Politique de confidentialité · Café Latte',
  description: 'Où sont conservées vos fiches, ce que partagent vos appareils et comment exercer vos droits sur ce serveur.'
})
</script>

<template>
  <PublicFrame>
    <div class="public-width interior legal-page">
      <header class="public-intro">
        <h1>Politique de confidentialité</h1>
        <p>Vous pouvez garder votre carnet sur un appareil ou confier sa synchronisation à un serveur Café Latte.</p>
      </header>
      <LatteMessage
        v-if="error"
        class="settings-alert"
        severity="error"
      >
        Les réglages de ce serveur sont momentanément indisponibles.
        <Button
          type="button"
          variant="link"
          @click="refresh()"
        >
          Réessayer
        </Button>
      </LatteMessage>
      <aside
        class="legal-summary"
        aria-label="En bref"
      >
        <h2>Où se trouve mon carnet ?</h2>
        <ul>
          <li>Le carnet local conserve les fiches et leurs pièces jointes sur votre appareil. Vous pouvez choisir de copier des événements dans le calendrier du téléphone.</li>
          <li>Avec un compte, le serveur reçoit votre adresse e-mail et héberge les fiches du carnet synchronisé.</li>
          <li>Vous choisissez de relier ou non votre Espace Professeurs PRONOTE.</li>
        </ul>
      </aside>
      <article class="legal-text">
        <section>
          <h2>Qui traite vos données ?</h2>
          <p>
            L’exploitation de ce serveur est assurée par <LegalOperator />, responsable de la gestion
            des comptes, de leur sécurité et, le cas échéant, de la facturation. Si votre établissement met le carnet à votre
            disposition, il peut aussi vous renseigner sur les usages pédagogiques qu’il a autorisés et
            vous orienter vers son délégué à la protection des données.
          </p>
        </section>
        <section>
          <h2>Utiliser le carnet local</h2>
          <p>
            Sur le web, les fiches et les fichiers joints sont enregistrés dans le stockage de votre
            navigateur. Toute personne qui utilise le même profil peut y accéder. Effacer les données du
            site efface le carnet local. Sur téléphone, le carnet local se trouve dans le stockage de l’application.
          </p>
        </section>
        <section id="durees">
          <h2>Ouvrir et sécuriser un compte</h2>
          <p>
            Votre adresse e-mail est nécessaire pour recevoir les codes de connexion. L’exploitant l’utilise
            pour vous fournir le service demandé. Pour protéger les comptes contre les tentatives répétées,
            il limite les demandes à partir d’empreintes de l’adresse e-mail et de l’adresse IP.
            Cette protection relève de son intérêt légitime à sécuriser le serveur.
          </p>
          <p v-if="instance?.turnstileSiteKey">
            Pour demander un code depuis le carnet ou son compagnon, votre navigateur contacte Cloudflare Turnstile.
            Cloudflare traite notamment votre adresse IP et des caractéristiques du navigateur pour détecter les demandes automatisées.
            Le carnet reçoit un jeton temporaire et le vérifie avant d’envoyer le code.
            <a
              href="https://www.cloudflare.com/turnstile-privacy-policy/"
              target="_blank"
              rel="noopener noreferrer"
            >Confidentialité de Turnstile</a>
          </p>
          <p v-if="instance?.emailLoginRestricted">
            L’exploitant tient une liste privée des adresses autorisées. Le serveur la consulte pour envoyer
            les codes, ouvrir les sessions et autoriser la synchronisation du carnet.
          </p>
          <dl v-if="durations">
            <dt>Code e-mail</dt>
            <dd>Valable {{ durationLabel(durations.loginCodeMinutes, 'minute') }}, utilisable une fois. La base de données conserve une empreinte du code.</dd>
            <dt>Session</dt>
            <dd>
              Sur le web, la session dure {{ durationLabel(durations.webSessionHours, 'hour') }}.
              <template v-if="rememberDays">
                Si vous choisissez de rester connecté sur votre appareil personnel, elle dure {{ durationLabel(rememberDays, 'day') }}.
              </template>
              Sur mobile, elle dure {{ durationLabel(durations.mobileSessionDays, 'day') }}. Vous pouvez vous déconnecter à tout moment. Le serveur conserve une empreinte du jeton de session.
              Le navigateur utilise le cookie de connexion <code>cafe_session</code>.
            </dd>
            <dt>Demandes de code</dt>
            <dd>
              Les compteurs limitent les demandes pendant {{ durationLabel(durations.loginRequestWindowMinutes, 'minute') }}. Les entrées expirées sont supprimées
              lors du nettoyage automatique du serveur.
            </dd>
          </dl>
          <p>
            Le navigateur conserve aussi vos préférences d’affichage. Café Latte n’utilise aucun traceur
            publicitaire ou de mesure d’audience.
          </p>
        </section>
        <section>
          <h2>Synchroniser les fiches et les fichiers</h2>
          <p>
            Pour fournir le carnet synchronisé, le serveur stocke vos séances, classes, devoirs, notes,
            écrans, liens et pièces jointes selon les réglages de conservation de cette instance. Supprimer une fiche la masque sur vos
            appareils. Le serveur en conserve le contenu avec la marque de suppression pour synchroniser les appareils
            hors ligne. Vous pouvez demander son effacement définitif à l’exploitant.
          </p>
          <p v-if="instance?.annualReset?.enabled">
            Chaque 30 août, le serveur efface les anciennes séances, réunions, conseils et tâches datées,
            ainsi que les fichiers devenus inutilisés. La bibliothèque « Mes séances », ses documents et les autres
            ressources permanentes restent disponibles. Vous pouvez sauvegarder votre carnet depuis « Mon compte ».
            Si une fiche effacée comporte des modifications en attente sur un téléphone, le compagnon en conserve
            une copie locale dans « Synchronisation ». Vous pouvez y copier le texte, exporter la fiche ou supprimer
            la copie. Le compagnon ne la renvoie pas au serveur.
          </p>
          <p>
            Un fichier joint qui n’est plus utilisé par une fiche est effacé lors d’un nettoyage<span v-if="durations">, au plus tôt {{ durationLabel(durations.unusedFileHours, 'hour') }} après son dernier envoi</span>. L’application mobile garde une copie du carnet
            pour le travail hors ligne. Se déconnecter conserve cette copie sur le téléphone. Les rappels
            sont programmés sur l’appareil.
          </p>
          <p>
            Si vous activez le calendrier du téléphone, le compagnon y copie le titre, les horaires, la
            classe, le lieu, le statut et une référence des événements choisis. Le service associé au
            calendrier du téléphone peut synchroniser ces copies sur vos autres appareils. Pour les
            retirer, décochez leurs types dans les réglages du compagnon.
          </p>
        </section>
        <section id="diagnostics">
          <h2>Signaler les erreurs techniques</h2>
          <p v-if="instance?.privacy?.diagnostics === true">
            Les rapports d’erreur Sentry sont activés sur ce serveur. En cas d’erreur de l’application,
            le navigateur ou le serveur envoie un rapport au projet Sentry choisi par l’exploitant.
            Cela s’applique aussi au carnet local ouvert dans ce navigateur.
          </p>
          <p v-else-if="instance?.privacy?.diagnostics === false">
            Les rapports d’erreur Sentry sont désactivés sur ce serveur, côté navigateur et côté serveur.
          </p>
          <p v-else>
            L’exploitant peut activer les rapports d’erreur Sentry pour le navigateur et le serveur.
            Le réglage de ce serveur s’affiche lorsque le carnet est joignable.
          </p>
          <p>
            Sur téléphone, ce réglage dépend de la version installée et s’applique aussi au carnet local.
            Vous pouvez vérifier son état dans <strong>Paramètres → Rapports d’erreur</strong>.
          </p>
          <p>
            Ces rapports servent à localiser et corriger les pannes. Ils contiennent la date, le type d’erreur
            et son emplacement dans le code. Le contenu des fiches, les fichiers, les identifiants, les codes
            de connexion et les captures d’écran en sont exclus. Le service qui reçoit le rapport voit
            l’adresse IP du navigateur, du téléphone ou du serveur qui se connecte à lui.
          </p>
          <p>
            La durée de conservation et le lieu de traitement dépendent du projet Sentry configuré.
            Pour le carnet web, les précisions de l’exploitant figurent ci-dessous. Sur mobile,
            l’application indique le domaine destinataire lorsque les rapports sont activés.
          </p>
        </section>
        <section id="pronote">
          <h2>Relier un compte professeur PRONOTE</h2>
          <p>
            Si vous choisissez la liaison, le serveur contacte le portail de votre établissement. Avec une
            connexion directe, votre identifiant et votre mot de passe transitent par le serveur Café Latte
            pour ouvrir la session professeur. Avec un ENT, vous vous identifiez
            sur le site de l’ENT avant de générer votre QR dans PRONOTE.
          </p>
          <p>
            Pour les échanges suivants, le serveur enregistre l’adresse de l’établissement et le nom du compte.
            Elle chiffre les identifiants de reconnexion de l’appareil, dont le jeton délivré par PRONOTE,
            et le lien privé du calendrier iCal lorsqu’il est fourni. Le chiffrement utilise AES-GCM avec
            une clé propre à ce serveur. Si PRONOTE demande un PIN, l’étape de vérification est conservée
            sous forme chiffrée<span v-if="durations"> et reste valable {{ durationLabel(durations.teacherPinMinutes, 'minute') }}</span>. Le mot de passe professeur ne sert pas aux synchronisations.
          </p>
          <p>
            Le serveur reçoit l’emploi du temps et, pour les séances consultées, le contenu du cahier de textes,
            les devoirs, leurs échéances et les documents associés. Elle garde des versions du cahier pour
            comparer les modifications. Lorsque vous publiez une séance ou un devoir, le contenu choisi
            est envoyé à votre établissement avec votre compte professeur.
          </p>
          <p>
            Dissocier l’établissement retire le jeton et le lien de calendrier associé. Pour un abonnement iCal
            ajouté séparément, utilisez « Retirer l’abonnement ». Les séances déjà importées restent dans votre
            carnet. Vous pouvez les y supprimer.
          </p>
        </section>
        <section>
          <h2>Qui reçoit quelles données ?</h2>
          <ul>
            <li>
              {{ instance?.privacy?.host || 'L’hébergeur de ce serveur' }} fournit le serveur et le stockage du carnet.
            </li>
            <li v-if="instance?.emailLogin">
              {{ instance.privacy?.mailProvider || 'Le service de messagerie de ce serveur' }} reçoit votre adresse
              et le message contenant votre code de connexion.
            </li>
            <li v-if="instance?.offer.mode === 'revenuecat'">
              Si votre compte est dispensé de paiement, le serveur vérifie votre adresse dans la liste privée de l’exploitant.
              Pour les comptes soumis à l’abonnement, RevenueCat reçoit un identifiant aléatoire et les informations d’achat nécessaires
              pour vérifier votre droit à la synchronisation. Lors d’un achat web, votre adresse e-mail sert à la
              facturation et Stripe traite le paiement. Sur mobile, Apple ou Google traite l’achat.
              Le serveur conserve l’identifiant et met en cache l’état de votre abonnement pendant cinq minutes.
            </li>
            <li>
              Si vous choisissez un fond illustré de Bing, de la NASA, du Metropolitan Museum of Art ou du Cleveland Museum of Art pour l’écran de classe, votre appareil
              télécharge l’image auprès du fournisseur, qui reçoit alors votre adresse IP.
            </li>
            <li>
              L’agenda consulte calendrier.api.gouv.fr pour les jours fériés du territoire choisi et,
              si vous choisissez une zone de vacances scolaires, data.education.gouv.fr pour ses dates.
              Sur le web, le serveur Café Latte interroge ces services. Sur mobile, le téléphone les
              contacte directement et leur communique son adresse IP. Les requêtes portent uniquement
              sur le calendrier public. Sur le téléphone, vous pouvez désactiver ces affichages dans <strong>Paramètres → Agenda et calendriers → Calendrier scolaire</strong>.
            </li>
          </ul>
          <p v-if="instance?.privacy?.providers">
            {{ instance.privacy.providers }}
          </p>
          <p v-else>
            Pour connaître les prestataires de ce serveur, les pays de traitement et les garanties
            applicables aux éventuels transferts hors de l’Espace économique européen, contactez <LegalOperator />.
          </p>
        </section>
        <section>
          <h2>Fermer son compte et exercer ses droits</h2>
          <p>
            Vous pouvez demander l’accès à vos données, leur rectification ou leur effacement, ainsi que la
            limitation du traitement. Selon le traitement, vous pouvez aussi demander leur portabilité ou
            vous opposer à leur utilisation au titre de l’intérêt légitime.
          </p>
          <p>
            Dans le carnet web, le navigateur conserve vos brouillons de saisie sur cet appareil.
            Les brouillons du compte sont effacés à la déconnexion. Vous pouvez aussi les abandonner dans la fiche.
            Vous pouvez télécharger vos fiches et fichiers joints dans <strong>Mon compte → Sauvegarde du carnet</strong> sur le web ou <strong>Paramètres → Sauvegarde du carnet</strong> sur le téléphone.
            Cette copie lisible reste à l’emplacement que vous choisissez, sous votre contrôle.
          </p>
          <p>
            Dans « Mon compte », choisissez « Supprimer mon compte » pour effacer les données du carnet synchronisé et révoquer ses sessions.
            Les documents deviennent immédiatement inaccessibles. Le nettoyage du serveur reprend leur effacement si le stockage est indisponible.
            Un carnet local se supprime sur l’appareil qui le conserve. Les sauvegardes déjà exportées restent sous votre contrôle.
            Pour arrêter un abonnement, résiliez-le auprès du service d’achat. Pour toute autre demande, contactez <LegalOperator />. Lors de la suppression du compte,
            les justificatifs soumis à une obligation légale de conservation suivent les durées applicables.
          </p>
          <p v-if="instance?.privacy?.retention">
            {{ instance.privacy.retention }}
          </p>
          <p v-else>
            Les délais de rotation des sauvegardes et des journaux techniques dépendent du serveur.
            Vous pouvez les demander à l’exploitant.
          </p>
        </section>
        <p class="legal-updated">
          Mis à jour le 23 novembre 2026.
        </p>
      </article>
    </div>
  </PublicFrame>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/breakpoints' as *;

.settings-alert {
  margin-block-end: var(--space-6);

  :deep(.message-body) {
    row-gap: var(--space-5);
  }
}

.legal-summary {
  background: var(--foam);
  border-radius: var(--radius-lg);
  padding: var(--space-5) var(--space-6);
  margin-bottom: var(--space-10);

  h2 {
    font-size: var(--text-xl);
    line-height: normal;
    color: var(--espresso);
    margin-bottom: var(--space-2);
  }

  ul {
    margin: 0;
    padding-left: var(--space-5);
    display: grid;
    gap: var(--space-1);
    line-height: 1.5;
  }
}

.legal-text {
  dl {
    display: grid;
    grid-template-columns: minmax(150px, 0.3fr) 1fr;
    gap: var(--space-3) var(--space-6);
  }

  dt {
    font-weight: var(--weight-bold);
  }

  dd {
    margin: 0;
  }

  code {
    font-size: 0.9em;
    background: var(--foam);
    padding: 1px var(--space-1);
    border-radius: var(--radius-xs);
  }
}

@media (width <= #{$public-compact}) {
  .legal-text dl {
    grid-template-columns: 1fr;
    gap: var(--space-1);

    dd {
      margin-bottom: var(--space-2);
    }
  }
}
</style>
