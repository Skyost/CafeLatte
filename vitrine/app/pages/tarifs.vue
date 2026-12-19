<script setup lang="ts">
import { NuxtLink } from '#components'
import { ArrowRight, Check, HardDrive, Info, Layers3, Minus, Server } from '@lucide/vue'

const { refresh, paid, status, hasAnnual, cycle, annualQuote, price, period, notice } = usePublicOffer()
const carnetLinks = useCarnetLinks()
// true: included, false: not included, string: detail.
const comparison: {
  label: string
  values: [boolean | string, boolean | string, boolean | string]
}[] = [
  { label: 'Agenda, cahier de textes et pense-bête', values: [true, true, true] },
  { label: 'Écran de classe et export PDF', values: [true, true, true] },
  { label: 'Import iCal et export d’un événement', values: [true, true, true] },
  { label: 'Synchronisation web et téléphone', values: [false, true, true] },
  { label: 'Fichiers et liens joints aux séances', values: [true, true, true] },
  { label: 'Actualisation de l’emploi du temps PRONOTE', values: [false, true, true] },
  { label: 'Lien privé pour votre calendrier', values: [false, true, true] },
  { label: 'Échanges avec le cahier de textes PRONOTE', values: [false, 'Liaison facultative', 'Liaison facultative'] },
  { label: 'Où sont les données', values: ['Ce navigateur', 'Le serveur Café Latte', 'Votre serveur'] },
  { label: 'Ce qu’il faut fournir', values: ['Rien', 'Une adresse e-mail', 'Un serveur et une messagerie'] }
]
usePublicPageSeo({
  title: 'Tarifs · Café Latte',
  description: 'Comparez le carnet local, le carnet synchronisé et l’auto-hébergement.'
})
</script>

<template>
  <PublicFrame>
    <div class="public-width interior">
      <header class="public-intro">
        <h1>Les formules</h1>
        <p v-if="paid">
          Le carnet local est gratuit, car vos fiches restent sur votre appareil. Avec une formule sur
          abonnement, vous contribuez aux frais du serveur qui héberge et synchronise votre carnet.
          Vous pouvez aussi installer Café Latte gratuitement sur votre propre serveur.
        </p>
        <p v-else>
          Café Latte est gratuit. Les trois formules diffèrent par l’endroit où vivent vos fiches :
          dans votre navigateur, sur le serveur Café Latte pour les retrouver partout, ou sur votre
          propre serveur.
        </p>
      </header>
      <div class="pricing-columns">
        <section class="plan">
          <span class="plan-icon"><HardDrive /></span>
          <h2>Carnet local</h2>
          <p>Vos cours et vos notes restent dans ce navigateur, sans compte.</p>
          <div class="plan-price">
            Gratuit
          </div>
          <ul>
            <li><Check />Agenda, cahier de textes et pense-bête</li>
            <li><Check />Écran de classe et export PDF</li>
            <li><Check />Import iCal et export d’un événement</li>
            <li><Check />Aucun compte, données dans ce navigateur</li>
          </ul>
          <Button
            :href="carnetLinks.local"
            as="a"
            variant="outlined"
          >
            Ouvrir en local<ArrowRight :size="16" />
          </Button>
        </section>
        <section class="plan featured">
          <span class="plan-icon"><Layers3 /></span>
          <h2>Carnet synchronisé</h2>
          <p>Préparez vos cours chez vous et retrouvez-les depuis le navigateur de la salle de classe.</p>
          <BillingPlanQuote
            v-if="paid && price"
            v-model="cycle"
            :has-annual="hasAnnual"
            :price="price"
            :period="period"
            :annual-quote="annualQuote"
            featured
          />
          <div
            v-else
            class="plan-price"
          >
            {{ price ?? (status === 'loading' ? 'Voir l’offre du carnet' : 'Indisponible') }}
          </div>
          <ul>
            <li><Check />Données hébergées</li>
            <li><Check />Accès rapide depuis le navigateur</li>
            <li><Check />Connexion par code e-mail</li>
            <li><Check />Lien privé pour votre calendrier</li>
          </ul>
          <p
            v-if="notice"
            class="plan-note"
          >
            {{ notice }}
          </p>
          <Button
            v-if="status === 'loading' || status === 'open'"
            :href="cycle === 'annual' ? carnetLinks.signUp + '?formule=annuelle' : carnetLinks.signUp"
            as="a"
            variant="outlined"
          >
            {{
              status === 'loading' ? 'Consulter l’offre' : paid ? 'Choisir cette offre' : 'Créer mon carnet'
            }}<ArrowRight :size="16" />
          </Button>
          <Button
            v-if="status === 'error'"
            variant="outlined"
            @click="refresh()"
          >
            Actualiser
          </Button>
        </section>
        <section class="plan">
          <span class="plan-icon"><Server /></span>
          <h2>Auto-hébergement</h2>
          <p>Pour un établissement ou un enseignant qui administre son serveur.</p>
          <div class="plan-price">
            Gratuit<small>hors frais de serveur</small>
          </div>
          <ul>
            <li><Check />Le même carnet synchronisé</li>
            <li><Check />Logiciel sous licence MIT</li>
            <li><Check />Serveur, sauvegardes et données à votre charge</li>
          </ul>
          <Button
            :href="sourceCode.url"
            target="_blank"
            rel="noopener"
            as="a"
            variant="outlined"
          >
            Voir le code source<ArrowRight :size="16" />
          </Button>
        </section>
      </div>
      <p
        v-if="paid && price"
        class="price-terms"
      >
        Le formulaire de souscription affiche le
        montant et la périodicité avant validation. L’abonnement se gère ensuite depuis Mon compte.
      </p>

      <section
        class="compare"
        aria-labelledby="compare-title"
      >
        <h2 id="compare-title">
          Comparer en détail
        </h2>
        <div class="compare-scroll">
          <table>
            <thead>
              <tr>
                <td />
                <th scope="col">
                  Local
                </th>
                <th scope="col">
                  Synchronisé
                </th>
                <th scope="col">
                  Auto-hébergé
                </th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in comparison"
                :key="row.label"
              >
                <th scope="row">
                  {{ row.label }}
                </th>
                <td
                  v-for="(value, index) in row.values"
                  :key="index"
                >
                  <span
                    v-if="value === true"
                    class="compare-yes"
                  ><Check :size="17" /><span class="sr-only">Inclus</span></span>
                  <span
                    v-else-if="value === false"
                    class="compare-no"
                  ><Minus :size="17" /><span class="sr-only">Non inclus</span></span>
                  <template v-else>
                    {{ value }}
                  </template>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>

      <section
        class="pricing-questions"
        aria-labelledby="pricing-questions-title"
      >
        <h2 id="pricing-questions-title">
          À savoir
        </h2>
        <div>
          <article>
            <h3>Puis-je passer du carnet local au compte ?</h3>
            <p>
              Oui. Le compte démarre avec un carnet vide. Vos fiches locales restent dans le navigateur où
              vous les avez créées.
            </p>
          </article>
          <article v-if="paid">
            <h3>Que se passe-t-il à la fin d’un abonnement ?</h3>
            <p>
              Avec une formule payante, vos fiches restent consultables et vous pouvez les supprimer. Les
              modifications reprennent dès que l’abonnement est réactivé.
            </p>
          </article>
          <article v-if="paid">
            <h3>Pourquoi le carnet local est-il gratuit ?</h3>
            <p>
              Votre appareil conserve vos fiches. En mode synchronisé, un serveur les stocke et les transmet
              à vos appareils. C’est ce stockage qui coûte de l’argent.
            </p>
          </article>
          <article v-else>
            <h3>Quelle formule choisir ?</h3>
            <p>
              Le carnet local suffit sur un seul ordinateur. Pour préparer chez vous et retrouver vos cours en
              classe ou sur votre téléphone, choisissez le carnet synchronisé.
            </p>
          </article>
          <article v-if="!paid">
            <h3>Mes fiches peuvent-elles quitter le serveur ?</h3>
            <p>
              Oui. Depuis Mon compte, la sauvegarde du carnet exporte vos fiches et leurs fichiers joints dans
              un fichier que vous pouvez restaurer ailleurs.
            </p>
          </article>
        </div>
        <p
          class="notice pronote-notice"
          role="note"
        >
          <Info aria-hidden="true" />
          <span>
            La liaison avec PRONOTE dépend des accès ouverts par votre établissement et peut être interrompue si
            le service évolue. Vous pouvez toujours préparer vos séances, projeter vos consignes et exporter votre agenda.
          </span>
        </p>
        <Button
          to="/faq"
          :as="NuxtLink"
          variant="link"
        >
          Toutes les questions fréquentes<ArrowRight :size="15" />
        </Button>
      </section>
    </div>
  </PublicFrame>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/typography';
@use '@cafe-latte/web/styles/breakpoints' as *;

// The plans, their comparison and the questions asked before subscribing.
.pricing-columns {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: var(--space-4);
}

.plan {
  position: relative;
  background: var(--page);
  border: 1px solid var(--line);
  border-radius: var(--radius-lg);
  padding: clamp(18px, 2.25vw, 35px);
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  min-width: 0;

  h2 {
    font-size: clamp(1.42rem, 2.25vw, 2rem);
    line-height: 1.1;
  }

  p {
    color: var(--roast);
    line-height: 1.6;
    font-size: var(--text-control);
  }

  > p {
    font-size: var(--text-control);
    margin: var(--space-2) 0 0;
    min-height: 3.1em;
  }
}

.plan-icon {
  width: 40px;
  height: 40px;
  display: grid;
  place-items: center;
  background: var(--foam);
  color: var(--roast);
  border-radius: var(--radius-lg);
  margin-bottom: var(--space-5);

  svg {
    width: 21px;
  }
}

.plan-price {
  @include typography.menu-type;

  font-size: clamp(1.8rem, 3vw, 2.7rem);
  line-height: 1.12;
  margin: var(--space-6) 0 var(--space-3);
  overflow-wrap: anywhere;

  small {
    font: 500 0.82rem var(--sans);
    letter-spacing: 0;
    margin-left: var(--space-2);
    color: var(--muted);
  }
}

.plan {
  ul {
    align-self: stretch;
    border-top: 1px solid var(--line);
    margin: 0 0 var(--space-6);
    padding: var(--space-5) 0 0;
    list-style: none;
    display: grid;
    gap: var(--space-2);
  }

  li {
    display: flex;
    align-items: start;
    gap: var(--space-2);
    font-size: var(--text-md);
    line-height: 1.45;
  }

  li svg {
    color: var(--roast);
    width: 15px;
    height: 15px;
    flex: none;
    margin-top: 2px;
  }

  .button {
    margin-top: auto;
  }

  &.featured {
    background: var(--chrome);
    color: var(--on-chrome-strong);
    border-color: var(--chrome);
  }

  &.featured .plan-icon {
    background: var(--chrome-raised);
    color: var(--on-chrome-accent);
  }

  &.featured > p,
  &.featured li,
  &.featured small {
    color: var(--on-chrome);
  }

  &.featured ul {
    border-color: color-mix(in srgb, var(--on-chrome-muted) 35%, transparent);
  }

  &.featured li svg {
    color: var(--on-chrome-accent);
  }

  &.featured .button {
    background: var(--on-chrome);
    border-color: var(--on-chrome-muted);
    color: var(--chrome);
  }

  &.featured .button:hover {
    background: var(--on-chrome-strong);
  }

  p.plan-note {
    font-size: var(--text-sm);
    min-height: 0;
    margin: 0 0 var(--space-4);
    color: var(--on-chrome);
  }
}

.price-terms {
  font-size: var(--text-md);
  color: var(--muted);
  margin-top: var(--space-4);
}

.pronote-notice {
  margin-block: var(--space-6) var(--space-4);
}

.compare,
.pricing-questions {
  margin-top: clamp(40px, 6vw, 72px);

  > h2 {
    font-size: clamp(1.8rem, 3vw, 2.5rem);
    color: var(--espresso);
    margin-bottom: var(--space-5);
  }
}

.compare-scroll {
  overflow-x: auto;
  border: 1px solid var(--line);
  border-radius: var(--radius-lg);
  background: var(--page);
}

.compare table {
  width: 100%;
  min-width: 560px;
  border-collapse: collapse;
  font-size: var(--text-control);

  th,
  td {
    padding: var(--space-3) var(--space-4);
    border-bottom: 1px solid var(--line);
    text-align: center;
  }

  tbody tr:last-child > * {
    border-bottom: 0;
  }

  thead th {
    font-weight: var(--weight-bold);
    color: var(--espresso);
  }

  tbody th {
    text-align: left;
    font-weight: var(--weight-medium);
  }
}

.compare-yes {
  color: var(--roast);
}

.compare-no {
  color: var(--muted);
}

.pricing-questions {
  > div {
    display: grid;
    grid-template-columns: repeat(3, minmax(0, 1fr));
    gap: var(--space-4) var(--space-8);
  }

  h3 {
    font-size: var(--text-body);
    font-weight: var(--weight-bold);
    margin-bottom: var(--space-2);
  }

  p {
    color: var(--roast);
    line-height: 1.55;
    font-size: var(--text-control);
  }

  > .text-button {
    margin-top: var(--space-6);
  }
}

@media (width <= #{$public-wide}) {
  .plan {
    padding: var(--space-5);
  }

  .pricing-columns {
    gap: var(--space-3);
  }

  .pricing-questions > div {
    grid-template-columns: 1fr;
  }
}

@media (width <= #{$public-compact}) {
  .pricing-columns {
    grid-template-columns: 1fr;
  }

  .plan {
    padding: var(--space-6);

    > p {
      min-height: 0;
    }
  }

  .plan-price {
    margin-top: var(--space-4);
  }

  .plan-icon {
    margin-bottom: var(--space-3);
  }

  .compare table {
    min-width: 0;
    table-layout: fixed;
    font-size: var(--text-sm);

    th,
    td {
      padding: var(--space-3) var(--space-2);
      overflow-wrap: anywhere;
    }

    thead td {
      width: 38%;
    }

    tbody th {
      padding-left: var(--space-3);
    }
  }
}
</style>
