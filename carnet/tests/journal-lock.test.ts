import assert from 'node:assert/strict'
import { setImmediate } from 'node:timers/promises'
import test from 'node:test'
import { journalLock } from '../server/utils/journal-lock.ts'

test('la tâche confiée au serveur couvre la libération du verrou même si l’import échoue', async () => {
  const steps: string[] = []
  let background: Promise<void> | undefined
  const event = {
    waitUntil(task: Promise<unknown>) {
      background = task.then(() => {
        steps.push('finished')
      })
    }
  }
  const db = {
    async rows<T>() {
      await setImmediate()
      steps.push('locked')
      return [{ nonce: 'fixture' }] as T[]
    },
    async run() {
      await setImmediate()
      steps.push('released')
    }
  }
  const failure = new Error('Calendrier indisponible')
  const response = journalLock(event, db, 'enseignant@example.invalid', async () => {
    steps.push('import')
    throw failure
  })
  // The host must know about the work even if the client leaves during lock acquisition.
  assert.ok(background)
  await assert.rejects(response, failure)
  await background
  assert.deepEqual(steps, ['locked', 'import', 'released', 'finished'])
})
