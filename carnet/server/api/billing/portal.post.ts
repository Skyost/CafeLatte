export default defineEventHandler(async event => subscriptionPortal(event, await currentEmail(event)))
