/**
 * Return the authenticated account’s synchronization access. Free and exempt accounts can
 * synchronize without an active store purchase.
 */
export default defineEventHandler(async event => subscription(event, await currentEmail(event)))
