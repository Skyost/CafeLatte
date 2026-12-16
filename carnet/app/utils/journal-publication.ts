import type { LessonCategory } from '../../shared/lesson-categories.ts'
import type { JournalAccess } from '../../shared/teacher-journal.ts'
import { journalFields, type JournalField, type JournalText } from '../../shared/journal.ts'

/** State of one journal section, as compared by the server. */
export interface JournalFieldState {
  /** Comparison result for this section. Only the write state is eligible for publication. */
  state: string
  /** Plain-text value associated with the proposed section change, when supplied. */
  value?: string
  /** Explanation for a section requiring manual intervention. */
  reason?: string
  /** Publishing this section would also publish the other drafts of the PRONOTE journal. */
  whole?: boolean
}

/** Server reply to a read or a write of a lesson journal. */
export interface JournalReply {
  /** Portal to reconnect when the saved teacher link cannot access this journal. */
  connectPortal?: string
  /** Editability reported for this occurrence by the provider. */
  journalAccess?: JournalAccess
  /** The provider reported that no journal was found for this occurrence. */
  journalMissing?: boolean
  /** A write was confirmed by the provider on this request. */
  published?: boolean
  /** Provider-suggested homework due date when one is available. */
  nextDue?: string
  /** Publication date as returned by the teacher journal. */
  publication?: string
  /** An existing, populated journal with visibility handled by PRONOTE. */
  automaticPublication?: boolean
  /** Source of this comparison. Device reads can also offer per-block type changes. */
  provider?: string
  /** Content blocks and types observed on the provider, in provider order. */
  categories?: LessonCategory[]
  /** Pending types reconciled with the provider identifiers during this read. */
  categoryDrafts?: Record<string, string>
  /** Opaque comparison version to send back on the next write. A subsequent read can replace it. */
  key: string
  /** Per-section actions and reasons driving the publication UI. */
  fields: Partial<Record<JournalField, JournalFieldState>>
  /** Provider text present in the comparison. A missing section has no value here. */
  remote: Partial<JournalText>
  /** Notebook text present in the same comparison. */
  local: Partial<JournalText>
}

/** Steps reported while a lesson is being published. */
export type PublicationStep = 'read' | 'type' | JournalField

/** What a publication changed in PRONOTE, with the journal as read at the end. */
export interface PublicationOutcome {
  /** Most recent journal reply available when the publication operation completed. */
  reply: JournalReply
  /** Sections sent and confirmed by PRONOTE. */
  published: JournalField[]
  /** Content types changed in PRONOTE. */
  types: string[]
  /** Prepared types that the school does not offer. */
  unknownTypes: string[]
  /** The teacher declined to publish the other drafts of the journal. */
  declined?: boolean
  /** Later write failed after another section had already been confirmed. */
  writeError?: Error
}

type Request = <T>(body: Record<string, unknown>) => Promise<T>

/**
 * Publish an already-saved lesson through the linked teacher account. Start
 * with a detailed read, apply available per-block types and send each writable
 * section with the version just observed.
 *
 * @param request - Teacher API transport for the active account and school.
 * @param itemId - ID of the saved notebook lesson to read and publish.
 * @param drafts - Requested type names keyed by block, with `single` for a lone block.
 * @param confirmWhole - Ask before a section write would publish other drafts.
 * @param progress - Called before a read, category step or section write.
 * @returns Confirmed changes and the latest reply. Check `declined` and
 * `writeError` before reporting that all requested sections were published.
 * @throws If the initial read fails or a section write fails before any section is confirmed.
 */
export async function publishLesson(
  request: Request,
  itemId: string,
  drafts: Record<string, string>,
  confirmWhole: () => Promise<boolean>,
  progress: (step: PublicationStep) => void = () => {}
): Promise<PublicationOutcome> {
  const read = () => {
    progress('read')
    return request<JournalReply>({ action: 'read', itemId, nativeOnly: true })
  }
  let reply = await read()
  const types: string[] = [], unknownTypes: string[] = [], tried = new Set<string>()
  // Each type change stores the lesson again, so the journal is read anew before the next one.
  for (;;) {
    const blocks = reply.categories || []
    const pending = reply.categoryDrafts ?? drafts
    if (reply.provider !== 'device' || reply.journalAccess === 'locked') {
      break
    }
    const index = blocks.findIndex((block, i) => {
      const draft = pending[block.key] || (blocks.length === 1 ? pending.single : undefined)
      return draft && draft !== block.name && !tried.has(i + ':' + draft) && blocks.filter(b => b.key === block.key).length === 1
    })
    if (index < 0) {
      break
    }
    const block = blocks[index]!, value = (pending[block.key] || pending.single)!
    tried.add(index + ':' + value)
    progress('type')
    const choices = await request<{ options?: string[], key?: string }>({ action: 'categoryChoices', itemId, key: reply.key, blocks, index })
    // Loading the school's types may store the lesson, which renews the version to send.
    reply.key = choices.key ?? reply.key
    if (!choices.options?.includes(value)) {
      unknownTypes.push(value)
      continue
    }
    const set = await request<{ confirmed?: boolean }>({ action: 'categorySet', itemId, key: reply.key, blocks, index, value })
    if (!set.confirmed) {
      throw new Error('PRONOTE n’a pas confirmé le type « ' + value + ' ».')
    }
    types.push(value)
    reply = await read()
  }
  const published: JournalField[] = []
  const ready = (field: JournalField) => reply.fields[field]?.state === 'write'
  const whole = journalFields.some(field => ready(field) && reply.fields[field]?.whole)
  if (whole && !(await confirmWhole())) {
    return { reply, published, types, unknownTypes, declined: true }
  }
  for (const field of journalFields) {
    if (!ready(field)) {
      continue
    }
    progress(field)
    try {
      const after = await request<JournalReply>({
        action: 'write',
        itemId,
        field,
        publishWholeJournal: whole && reply.fields[field]!.whole === true,
        key: reply.key,
        value: reply.fields[field]!.value,
        expected: reply.remote[field]
      })
      if (!after.published) {
        throw new Error('PRONOTE n’a pas confirmé l’envoi. Relisez la séance.')
      }
      reply = after
    }
    catch (error) {
      if (!published.length || !(error instanceof Error)) {
        throw error
      }
      return { reply, published, types, unknownTypes, writeError: error }
    }
    published.push(field)
  }
  return { reply, published, types, unknownTypes }
}
