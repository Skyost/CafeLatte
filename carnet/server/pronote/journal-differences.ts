import { assignmentDate, type JournalBlock } from '../../shared/journal-blocks.ts'
import type { Assignment } from '../../shared/assignments.ts'
import type { JournalDifference, JournalField } from '../../shared/journal.ts'
import { documentText, type LessonAttachment } from '../../shared/lesson-document.ts'
import { normalizedOps } from './journal-parts.ts'

/** Explain a structured change using the same body, deadline and attachment values as synchronization. */
export function journalDifferences(field: JournalField, local: JournalBlock[] | Assignment[], remote: JournalBlock[] | Assignment[]) {
  const differences: JournalDifference[] = []
  function compare(label: string, a = '', b = '') {
    if (a !== b) {
      differences.push({ label, local: a, remote: b })
    }
  }
  function documents(label: string, a: LessonAttachment[] = [], b: LessonAttachment[] = []) {
    for (let j = 0; j < Math.max(a.length, b.length); j++) {
      const left = a[j], right = b[j]
      const name = label + 'Document ' + (j + 1)
      compare(name, left?.label, right?.label)
      const target = (file?: LessonAttachment) => file?.url || file?.fileId || file?.providerName
      if (target(left) !== target(right) && (left?.label !== target(left) || right?.label !== target(right))) {
        compare(name + ' · Destination', target(left), target(right))
      }
      else if (left?.libraryId && right?.libraryId && left.libraryId !== right.libraryId && left.label === right.label) {
        compare(name + ' · Bibliothèque PRONOTE', left.label + ' (ressource sélectionnée)', right.label + ' (autre ressource du même nom)')
      }
    }
  }
  const length = Math.max(local.length, remote.length)
  for (let i = 0; i < length; i++) {
    const before = differences.length
    const prefix = length > 1 ? (field === 'content' ? 'Contenu ' : 'Devoir ') + (i + 1) + ' · ' : ''
    const left = local[i], right = remote[i]
    if (field === 'content') {
      const a = left as JournalBlock | undefined, b = right as JournalBlock | undefined
      compare(prefix + 'Titre', a?.title, b?.title)
      compare(prefix + 'Type de contenu', a?.plannedCategory, b?.plannedCategory)
      const localOps = a?.ops || [], remoteOps = b?.ops || []
      if (normalizedOps(localOps) !== normalizedOps(remoteOps)) {
        const leftText = documentText(localOps), rightText = documentText(remoteOps)
        const formatted = localOps.some(op => op.attributes) || remoteOps.some(op => op.attributes)
        if (formatted) {
          differences.push({ label: prefix + (leftText === rightText ? 'Mise en forme' : 'Texte'), local: localOps, remote: remoteOps })
        }
        else {
          compare(prefix + 'Texte', leftText, rightText)
        }
      }
    }
    else {
      const a = left as Assignment | undefined, b = right as Assignment | undefined
      compare(prefix + 'Consigne', a?.text, b?.text)
      compare(prefix + 'Échéance', assignmentDate(a?.due)?.split('-').reverse().join('/') || a?.due,
        assignmentDate(b?.due)?.split('-').reverse().join('/') || b?.due)
    }
    documents(prefix, left?.attachments, right?.attachments)
    // Only surface technical identities when they explain an otherwise invisible difference.
    if (before === differences.length) {
      if (left && right) {
        compare(prefix + 'Référence PRONOTE', left.id, right.id)
      }
      else {
        compare(prefix + 'Présence', left ? 'Présent' : '', right ? 'Présent' : '')
      }
    }
  }
  return differences
}
