import { resetSchoolYear } from '../../utils/school-year'
import { database } from '#platform'

/**
 * Expire sign-in state, advance annual agenda cleanup, then prune unreferenced files. The file
 * grace period comes from this instance’s effective retention settings.
 */
export default defineTask({
  meta: {
    description: 'Supprimer les entrées expirées et les pièces jointes inutilisées du carnet.'
  },
  async run({ context }) {
    const db = await database({ context })
    const now = Date.now()
    await db.batch(['throttles', 'challenges', 'sessions', 'teacher_challenges', 'erased_sessions'].map(table => ({
      sql: 'DELETE FROM ' + table + ' WHERE expires<=?',
      args: [now]
    })))
    const config = instanceConfig({ context })
    await resetSchoolYear(db, now, config)
    await pruneLessonFiles({ context }, db, now, config.durations.unusedFileHours)
    return { result: 'ok' }
  }
})
