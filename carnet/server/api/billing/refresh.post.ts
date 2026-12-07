/**
 * Recheck the entitlement after a purchase or restore. This rate-limited endpoint bypasses the
 * normal short-lived status cache.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  await limit(event, 'billing-refresh:' + email, 10, 600000)
  return subscription(event, email, true)
})
