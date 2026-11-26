export default defineEventHandler(async event => checkoutAccount(event, await currentEmail(event)))
