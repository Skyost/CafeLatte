import type { Content } from 'pdfmake/interfaces'
import { palette } from '@cafe-latte/shared/palette'
import signature from '@cafe-latte/shared/brand/logo.svg?raw'
import { courseSessions } from '#shared/course-library'
import { blocksOf } from '#shared/journal-blocks'
import { documentText } from '#shared/lesson-document'
import type { PlannerItem } from '#shared/planner'
import { notebookPdf } from './notebook-pdf'
import { formatDate } from './planner'

/** A printable chronological progression, with chapter headings, materials and assigned work. */
export async function coursePdf(title: string, courses: PlannerItem[], items: PlannerItem[]) {
  const pdf = await notebookPdf()
  const { espresso, crema, muted } = palette.light
  const content: Content[] = [
    { svg: signature, width: 82, margin: [0, 0, 0, 22] },
    { text: 'Progression pédagogique', color: crema, bold: true, fontSize: 11 },
    { text: title, font: 'Display', fontSize: 30, margin: [0, 4, 0, 12] }
  ]
  const sessions = courseSessions(items)
  const chapters = new Map(items.filter(i => i.data.kind === 'courseChapter').map(i => [i.id, i.data.title]))
  const firstUse = (id: string) => Date.parse(sessions.get(id)?.[0]?.data.start || '') || Infinity
  const progression = [...courses].sort((a, b) => firstUse(a.id) - firstUse(b.id) || a.data.title.localeCompare(b.data.title, 'fr'))
  for (const { id, data } of progression) {
    const uses = sessions.get(id) || []
    const chapter = chapters.get(data.chapterId || '')
    content.push({ text: [chapter, ...uses.map(s => [formatDate(s.data.start!, { dateStyle: 'long' }), s.data.group].filter(Boolean).join(' · '))].filter(Boolean).join('   ·   '), color: crema, fontSize: 10, margin: [0, 14, 0, 3] },
      { text: data.title, font: 'Display', fontSize: 19, margin: [0, 0, 0, 5] })
    for (const block of blocksOf(data)) {
      if (block.title && block.title !== data.title) {
        content.push({ text: block.title, bold: true })
      }
      content.push({ text: documentText(block.ops) })
      for (const file of block.attachments) {
        content.push({ text: file.label, link: file.url, color: crema, italics: true })
      }
    }
    for (const work of data.assignments || []) {
      content.push({ text: 'Travail à faire · ' + work.text, margin: [0, 5, 0, 0] })
      for (const file of work.attachments || []) {
        content.push({ text: file.label, link: file.url, color: crema, italics: true })
      }
    }
  }
  const output = pdf.createPdf({
    info: { title: 'Progression pédagogique · ' + title, author: 'Café Latte' },
    pageSize: 'A4', pageMargins: [42, 38, 42, 42],
    defaultStyle: { fontSize: 11, color: espresso, lineHeight: 1.15 }, content,
    footer: (n, total) => ({ text: title + '    ·    ' + n + ' / ' + total, alignment: 'right', color: muted, fontSize: 9, margin: [42, 12] })
  })
  return new File([await output.getBlob()], 'Progression - ' + title + '.pdf', { type: 'application/pdf' })
}
