import { database } from '#platform'

export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  return journalComparison(await database(event), email, getRouterParam(event, 'id')!)
})
