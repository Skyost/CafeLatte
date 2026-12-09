<script setup lang="ts">
import type { AnnualOfferQuote, BillingCycle } from '@cafe-latte/web/instance'

defineProps<{
  /** The full amount due for the selected billing cycle and its localized interval. */
  price: string
  period?: string | null
  hasAnnual: boolean
  annualQuote?: AnnualOfferQuote
  /** Use the public site's dark featured-card palette. */
  featured?: boolean
  disabled?: boolean
}>()
const cycle = defineModel<BillingCycle>({ required: true })
</script>

<template>
  <div
    class="billing-quote"
    :class="{ 'billing-quote-featured': featured }"
  >
    <BillingCyclePicker
      v-if="hasAnnual"
      v-model="cycle"
      :saving="annualQuote?.saved"
      :disabled="disabled"
    />
    <div
      class="quote-summary"
      aria-live="polite"
      aria-atomic="true"
    >
      <div class="quote-price">
        <strong>{{ price }}</strong>
        <span v-if="period">{{ period }}</span>
      </div>
      <span
        v-if="cycle === 'annual' && annualQuote"
        class="quote-comparison"
      >soit <strong>{{ annualQuote.monthlyEquivalent }}</strong> par mois</span>
    </div>
  </div>
</template>

<style scoped lang="scss">
@use '@cafe-latte/web/styles/typography';
@use '@cafe-latte/web/styles/breakpoints' as *;

.billing-quote {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-3) var(--space-6);
  max-width: 100%;
  color: var(--espresso);

  :deep(.seg) {
    max-width: 100%;
  }
}

.quote-summary {
  display: grid;
  gap: var(--space-1);
  min-width: 0;
}

.quote-price {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-1) var(--space-2);
  align-items: baseline;
  line-height: 1.1;

  strong {
    font-family: var(--serif);
    font-weight: var(--weight-regular);
    font-size: clamp(2rem, 3vw, 2.65rem);
    line-height: 1;
    letter-spacing: -.035em;
    overflow-wrap: anywhere;
  }

  > span {
    font-size: var(--text-md);
    color: var(--muted);
  }
}

.quote-comparison {
  font-size: var(--text-sm);
  line-height: 1.45;
  color: var(--muted);
}

.billing-quote-featured {
  display: grid;
  align-self: stretch;
  gap: var(--space-4);
  margin-block: var(--space-4);
  color: var(--on-chrome-strong);

  .quote-price strong {
    @include typography.menu-type;
  }

  .quote-price > span,
  .quote-comparison {
    color: var(--on-chrome-muted);
  }

  :deep(.seg) {
    width: 100%;
    background: var(--chrome-raised);
    border-color: color-mix(in srgb, var(--on-chrome-muted) 24%, var(--chrome));
    padding: var(--space-1);
    border-radius: var(--radius-lg);

    button {
      flex: 1 1 auto;
      padding-inline: var(--space-2);
      border-radius: var(--radius-sm);
      color: var(--on-chrome);

      &:enabled:not([aria-pressed='true']):hover {
        background: color-mix(in srgb, var(--on-chrome) 12%, var(--chrome-raised));
      }

      &[aria-pressed='true'] {
        background: var(--on-chrome);
        color: var(--chrome);
      }

      &:focus-visible {
        outline: var(--focus-ring);
        outline-color: var(--on-chrome-accent);
        outline-offset: var(--focus-offset);
      }
    }

    .cycle-saving {
      background: var(--on-chrome-accent);
      color: var(--chrome);
    }
  }
}

@media (width <= #{$md}) {
  .billing-quote {
    align-items: start;
    flex-direction: column;
  }
}
</style>
