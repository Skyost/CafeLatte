<script setup lang="ts">
const { data: instance } = usePublicInstance()
const paid = computed(() => instance.value?.offer.mode === 'revenuecat')
usePublicPageSeo({
  title: 'Conditions d’utilisation · Café Latte',
  description: 'Les conditions d\'utilisation de Café Latte.'
})
</script>

<template>
  <PublicFrame>
    <div class="public-width interior legal-page">
      <header class="public-intro">
        <h1>Conditions d’utilisation</h1>
        <p>Qui exploite votre carnet, comment l’utiliser et ce que couvre un éventuel abonnement.</p>
      </header>
      <article class="legal-text">
        <section>
          <h2>Le service</h2>
          <p>
            Café Latte réunit l’agenda, la préparation des séances, le pense-bête, les écrans de classe et
            l’export PDF. Ce site fait fonctionner le logiciel sur un serveur exploité par <LegalOperator />.
            <template v-if="instance?.privacy?.host">
              L’hébergement est assuré par {{ instance.privacy.host }}.
            </template>
            En utilisant le site, vous acceptez les présentes conditions.
          </p>
        </section>

        <section>
          <h2>Accès</h2>
          <p>
            Le carnet local est gratuit et conserve les fiches dans votre navigateur. Avec un compte,
            vous disposez d’un carnet synchronisé entre appareils. Utilisez une adresse e-mail que vous contrôlez et quittez
            votre session avant de laisser un poste partagé.
          </p>
          <NuxtLink to="/confidentialite#durees">Durées de validité des codes et des sessions</NuxtLink>
        </section>

        <section>
          <h2>Une utilisation raisonnable</h2>
          <ul>
            <li>
              Café Latte sert à préparer les cours. N’y enregistrez pas de données sensibles sur vos élèves
              (santé, situation familiale, appréciations nominatives) : elles relèvent des outils de
              l’établissement.
            </li>
            <li>Respectez les règles de votre établissement et les conditions d’utilisation de PRONOTE et de votre ENT.</li>
            <li>
              N’utilisez pas le service pour stocker des contenus illicites, ni pour perturber son fonctionnement
              ou celui des services auxquels il se connecte.
            </li>
          </ul>
        </section>

        <section>
          <h2>PRONOTE et les ENT</h2>
          <p>
            {{ pronoteNotice }} Vous pouvez utiliser le carnet sans relier d’établissement.
            Si vous activez la liaison, utilisez votre propre compte professeur dans le cadre autorisé par
            votre établissement. Une évolution du service ou des restrictions d’accès peuvent interrompre
            les échanges. Vous gardez accès aux séances déjà importées dans Café Latte.
          </p>
          <p>
            Café Latte vous demande toujours de comparer et de confirmer avant de reporter un texte dans PRONOTE.
            Vous restez responsable de ce qui est publié dans le cahier de textes de l’établissement : vérifiez
            chaque envoi dans PRONOTE.
          </p>
        </section>

        <section v-if="paid">
          <h2>Abonnement</h2>
          <p>
            L’abonnement contribue aux frais d’hébergement de votre carnet et de synchronisation entre vos
            appareils. Il ne confère aucun droit d’accès à PRONOTE. Le prix et la périodicité sont affichés lors de l’inscription et confirmés avant le paiement dans la boutique choisie. L’abonnement se renouvelle automatiquement ;
            vous pouvez le résilier à tout moment auprès du service utilisé pour souscrire (portail web, App Store ou Google Play).
          </p>
          <p>
            L’exploitant peut offrir la synchronisation à votre compte. Dans les autres cas,
            un abonnement actif permet de synchroniser vos modifications. Après son expiration,
            vous pouvez toujours consulter ou supprimer vos fiches.
          </p>
        </section>

        <section>
          <h2>Vos contenus</h2>
          <p>
            Vos fiches vous appartiennent. L’exploitant les conserve uniquement pour vous fournir le service, dans
            les conditions décrites par la
            <NuxtLink to="/confidentialite">politique de confidentialité</NuxtLink>. Pensez à garder une copie de ce
            qui compte, par exemple avec l’export PDF de l’agenda.
          </p>
        </section>

        <section>
          <h2>Disponibilité et responsabilité</h2>
          <p>
            Le logiciel Café Latte est fourni « tel quel » sous
            <a
              :href="sourceCode.url + '/-/blob/main/LICENSE'"
              target="_blank"
              rel="noopener"
            >licence MIT</a>.
            Dans les limites permises par la loi, vous l’utilisez à vos propres risques. Ses auteurs ne
            garantissent ni l’absence d’erreurs ni son adéquation à un usage particulier.
          </p>
          <p>
            Si vous utilisez un carnet hébergé par un tiers, vous conservez vos droits et recours auprès de
            l’exploitant, notamment la garantie légale de conformité lorsqu’elle s’applique.
            L’exploitant peut interrompre le service pour maintenance. Vous pouvez signaler une indisponibilité à
            <LegalOperator />.
          </p>
        </section>

        <section>
          <h2>Fin d’utilisation</h2>
          <p>
            Vous pouvez cesser d’utiliser le service à tout moment et demander la suppression de votre compte à
            <LegalOperator />. L’exploitant peut suspendre un compte qui ne respecte pas ces conditions.
          </p>
        </section>

        <section>
          <h2>Évolution des conditions</h2>
          <p>
            Ces conditions peuvent évoluer avec le service. La date de mise à jour figure ci-dessous. Elles sont
            régies par le droit français.
          </p>
        </section>

        <p class="legal-updated">
          Mis à jour le 21 novembre 2026.
        </p>
      </article>
    </div>
  </PublicFrame>
</template>

<style lang="scss" scoped>
.legal-text {
  counter-reset: h2;

  h2 {
    counter-increment: h2;
  }

  h2::before {
    content: counter(h2) '. '
  }
}
</style>
