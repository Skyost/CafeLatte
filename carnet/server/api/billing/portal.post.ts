/**
 * Return the management URL supplied by the store for this account, or HTTP 404 when management
 * must be opened in the purchasing service.
 */
export default defineEventHandler(async event => subscriptionPortal(event, await currentEmail(event)))
