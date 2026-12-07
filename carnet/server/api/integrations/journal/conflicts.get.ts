import { database } from '#platform'

/** Return unresolved journal differences grouped by lesson for the authenticated notebook. */
export default defineEventHandler(async event => ({
  conflicts: await journalConflicts(await database(event), await currentEmail(event))
}))
