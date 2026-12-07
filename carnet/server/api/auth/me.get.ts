export default defineEventHandler(async event => ({ email: await currentEmail(event), accountId: event.context.notebookId }))
