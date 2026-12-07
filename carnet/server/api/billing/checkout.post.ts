/**
 * Return the public Web Billing key and store identity for an eligible account. Existing and exempt
 * subscribers receive a conflict before checkout opens.
 */
export default defineEventHandler(async event => checkoutAccount(event, await currentEmail(event)))
