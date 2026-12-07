/**
 * Return the current email and notebook account ID. The ID lets a client distinguish a newly
 * created account that reuses the same email address.
 */
export default defineEventHandler(async event => ({ email: await currentEmail(event), accountId: event.context.notebookId }))
