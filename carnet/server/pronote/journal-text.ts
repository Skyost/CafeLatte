import { diffWordsWithSpace } from 'diff'
import { documentHtml, documentText, escapeDocumentText, readFragment, type FragmentText, type TextOp } from '../../shared/lesson-document.ts'

/**
 * Apply wording corrections to the original PRONOTE markup when rebuilding it
 * would lose styles or embedded links. A replacement must stay within one
 * editable text node. Link labels and structural line breaks are not editable.
 */
export function reviseJournalText(html: string, desired: TextOp[]): string | undefined {
  const nodes: FragmentText[] = []
  const original = readFragment(html, nodes)
  const before = documentText(original.ops), after = documentText(desired)
  if (before === after) {
    return
  }
  // Bound the cost of comparing large pasted documents. The normal editor
  // serializer already handles full rewrites of supported markup.
  const changes = diffWordsWithSpace(before, after, { maxEditLength: 160 })
  if (!changes) {
    return
  }
  let offset = 0, index = 0
  const revised = new Map<FragmentText, string>()
  for (let i = 0; i < changes.length; i++) {
    const change = changes[i]!
    if (!change.added && !change.removed) {
      offset += change.value.length
      continue
    }
    const removed = change.removed ? change.value : ''
    let added = change.added ? change.value : ''
    const next = changes[i + 1]
    if (change.removed && next?.added) {
      added = next.value
      i++
    }
    if (/[\r\n]/.test(removed + added)) {
      return
    }
    while (index < nodes.length && nodes[index]!.offset + nodes[index]!.text.length <= offset) {
      index++
    }
    // At a paragraph end an insertion belongs to the preceding text. Between
    // two inline styles, choosing either side would silently decide its style.
    const previous = nodes[index - 1]
    let node = nodes[index]
    if (!removed && previous && previous.offset + previous.text.length === offset) {
      if (node?.offset === offset) {
        return
      }
      node = previous
    }
    if (!node || offset < node.offset || offset + removed.length > node.offset + node.text.length) {
      return
    }
    const current = revised.get(node) ?? node.text
    const start = offset - node.offset + current.length - node.text.length
    revised.set(node, current.slice(0, start) + added + current.slice(start + removed.length))
    offset += removed.length
  }
  let result = '', cursor = 0
  for (const [node, text] of revised) {
    result += html.slice(cursor, node.start) + escapeDocumentText(text).replaceAll('\u00a0', '&nbsp;')
    cursor = node.end
  }
  result += html.slice(cursor)
  const checked = readFragment(result)
  if (documentHtml(checked.ops) === documentHtml(desired)
    && JSON.stringify(checked.attachments) === JSON.stringify(original.attachments)) {
    return result
  }
}
