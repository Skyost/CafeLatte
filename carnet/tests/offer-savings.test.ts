import assert from 'node:assert/strict'
import test from 'node:test'
import { annualOfferQuote, type PublicOffer } from '@cafe-latte/web/instance'

const offer: PublicOffer = {
  mode: 'revenuecat',
  available: true,
  amount: '0,99 €',
  period: 'par mois',
  annualAmount: '9,99 €'
}

test('la réduction compare le montant annuel à douze mensualités de la même devise', () => {
  const format = (amount: number, currency: string) => new Intl.NumberFormat('fr-FR', { style: 'currency', currency }).format(amount)
  for (const [monthly, annual, currency, equivalent, saved] of [
    ['0,99 €', 'EUR 9.99', 'EUR', 0.83, 1.89],
    ['2 CHF', '20 CHF', 'CHF', 1.67, 4],
    ['1\u202f250 JPY', 'JPY 10 000', 'JPY', 833, 5000]
  ] as const) {
    assert.deepEqual(annualOfferQuote({ ...offer, amount: monthly, annualAmount: annual }), {
      saved: format(saved, currency), monthlyEquivalent: format(equivalent, currency)
    })
  }
})

test('l’équivalent mensuel dépend uniquement du prix annuel et de sa devise', () => {
  for (const changes of [
    { amount: null }, { amount: 'Dès 2 €' }, { amount: 'CHF 2 EUR' }, { amount: '9 USD' },
    { amount: '0,50 €' }
  ]) {
    assert.deepEqual(annualOfferQuote({ ...offer, ...changes }), {
      monthlyEquivalent: '0,83\u00a0€'
    })
  }
  assert.deepEqual(annualOfferQuote({ ...offer, amount: '2 €', annualAmount: '24 €' }), { monthlyEquivalent: '2,00\u00a0€' })
  assert.equal(annualOfferQuote({ ...offer, annualAmount: '10,02 €' })?.monthlyEquivalent, '0,84\u00a0€')
})

test('aucun détail annuel quand l’offre est gratuite, indisponible ou son montant illisible', () => {
  for (const changes of [
    { mode: 'free' as const }, { available: false }, { annualAmount: undefined },
    { annualAmount: '1,235 €' }, { annualAmount: '2' }
  ]) {
    assert.equal(annualOfferQuote({ ...offer, ...changes }), undefined)
  }
})
