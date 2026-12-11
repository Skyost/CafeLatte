import { lessonBody } from '#shared/journal-blocks'
import type { PlannerItem } from '#shared/planner'

/** Compare words without case, accents or superscripts, so “seance” finds “Séance” and “5e” finds “5ᵉ”. */
export function fold(text: string) {
  return text.normalize('NFKD').replace(/\p{Diacritic}/gu, '').toLocaleLowerCase('fr')
}

/** A notebook entry matching every word of the query, with the passage to display. */
export interface SearchResult {
  /** Original matching notebook record used to open the corresponding editor. */
  item: PlannerItem
  /** Short extract around the first match in the body, when the title alone does not match. */
  excerpt?: string
}

function excerptOf(body: string, words: string[]) {
  const folded = fold(body)
  const at = Math.min(...words.map(word => folded.indexOf(word)).filter(index => index >= 0))
  if (!Number.isFinite(at)) {
    return undefined
  }
  const from = Math.max(0, at - 40)
  const text = body.slice(from, from + 140).replace(/\s+/g, ' ').trim()
  return (from > 0 ? '…' : '') + text + (from + 140 < body.length ? '…' : '')
}

/** Search titles first, then classes, rooms, lesson content, homework, checklists and links. */
export function searchNotebook(items: PlannerItem[], query: string, now = Date.now(), limit = 40): SearchResult[] {
  const words = fold(query).split(/\s+/).filter(Boolean)
  if (!words.length) {
    return []
  }
  const scored: (SearchResult & { score: number })[] = []
  for (const item of items) {
    const { data } = item
    if (data.sourceCalendarKind === 'excluded' || ['courseLevel', 'courseChapter', 'courseClass'].includes(data.kind)) {
      continue
    }
    const heading = [data.title, data.lessonTitle, data.group, data.location].filter(Boolean).join(' ')
    const body = [
      (data.kind === 'lesson' || data.kind === 'course') ? lessonBody(data) : data.content,
      data.homework,
      ...(data.todos || []).map(todo => todo.text),
      data.url
    ].filter(Boolean).join('\n')
    const foldedHeading = fold(heading)
    const all = foldedHeading + '\n' + fold(body)
    if (!words.every(word => all.includes(word))) {
      continue
    }
    const inHeading = words.every(word => foldedHeading.includes(word))
    // Closer dates come first among equally relevant results, so this week's lesson precedes last year's.
    const distance = data.start ? Math.abs(Date.parse(data.start) - now) / 86_400_000 : 365
    scored.push({
      item,
      excerpt: inHeading ? undefined : excerptOf(body, words),
      score: (inHeading ? 0 : 1000) + Math.min(distance, 999)
    })
  }
  return scored
    .sort((a, b) => a.score - b.score)
    .slice(0, limit)
    .map(({ item, excerpt }) => ({ item, excerpt }))
}
