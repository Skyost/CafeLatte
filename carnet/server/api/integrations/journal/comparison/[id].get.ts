import { database } from '#platform'

/**
 * Compare one lesson with the most recent stored PRONOTE observation. Opening this comparison does
 * not request a fresh remote read.
 */
export default defineEventHandler(async (event) => {
  const email = await currentEmail(event)
  return journalComparison(await database(event), email, getRouterParam(event, 'id')!)
})
