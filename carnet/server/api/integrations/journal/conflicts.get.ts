import { database } from '#platform'

export default defineEventHandler(async event => ({
  conflicts: await journalConflicts(await database(event), await currentEmail(event))
}))
