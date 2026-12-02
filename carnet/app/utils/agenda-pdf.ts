import { palette } from '@cafe-latte/shared/palette'
import signature from '@cafe-latte/shared/brand/logo.svg?raw'
import displayFont from '@fontsource/dm-serif-text/files/dm-serif-text-latin-400-normal.woff?inline'
import type { Content, TableCell, TDocumentDefinitions } from 'pdfmake/interfaces'
import { timetableNotice } from '#shared/planner'
import { assignmentDue, lessonBody } from '#shared/journal-blocks'
import { assignmentsOf } from '#shared/assignments'
import type { PlannerItem } from '~/composables/useWorkspace'
import { dateKey, eventsForDate, formatDate, hour, kindNames, weekDays } from './planner'

const { espresso: ink, muted, crema, foam, paper, line, caramel } = palette.light

/** Clip overnight events to the local date printed in this column. */
function eventHours(item: PlannerItem, date: Date) {
  const { start, end } = item.data
  const from = dateKey(start!) < dateKey(date) ? '00:00' : hour(start!)
  return end ? from + ' – ' + (dateKey(end) > dateKey(date) ? '24:00' : hour(end)) : from
}

/** Collect the course type, class, room and any change to the scheduled lesson. */
function details(item: PlannerItem) {
  const d = item.data
  const types = d.kind === 'lesson' ? [...new Set(d.lessonCategories?.map(b => b.name))] : []
  return [types.join(' · ') || kindNames[d.kind], d.group, d.location,
    timetableNotice(d), d.hidden || item.hiddenByRule ? 'Cours masqué' : ''].filter(Boolean).join(' · ')
}

/** Keep the event heading together while letting journal text and homework flow onto later pages. */
function dayContent(day: Date, items: PlannerItem[], compact: boolean): Content[] {
  const rows = eventsForDate(items, day)
  if (!rows.length) return [{ text: 'Aucun événement.', color: muted }]
  return rows.flatMap((item): Content[] => {
    const d = item.data
    const entries: Content[] = [{
      table: {
        widths: ['*', 'auto'],
        body: [[{
          stack: [
            { text: d.title, bold: true, fontSize: compact ? 12 : 14 },
            { text: details(item), color: muted, fontSize: 9 }
          ]
        }, {
          table: {
            body: [[{ text: eventHours(item, day), bold: true, color: crema, fillColor: foam, fontSize: 9.5, margin: [6, 3] }]]
          },
          layout: 'noBorders'
        }]]
      },
      layout: {
        hLineWidth: i => i === 0 ? 0.7 : 0,
        hLineColor: () => line,
        vLineWidth: () => 0,
        paddingLeft: () => 0,
        paddingRight: () => 0,
        paddingTop: () => compact ? 4 : 7,
        paddingBottom: () => compact ? 2 : 4
      }
    }]
    if (d.lessonTitle) entries.push({ text: d.lessonTitle, bold: true })
    if (d.kind === 'lesson') {
      const body = lessonBody(d)
      if (body) entries.push({ text: body })
      for (const [i, task] of assignmentsOf(d).entries()) {
        entries.push({
          text: [
            { text: i === 0 ? 'Travail à faire   ' : '•   ', color: crema, bold: true },
            task.text,
            ...(task.due ? [{ text: '  ·  ' + assignmentDue(task.due), color: muted }] : [])
          ],
          margin: [0, compact ? 1 : 3, 0, 0]
        })
      }
    }
    return [{ stack: entries, margin: [0, 0, 0, compact ? 4 : 8] }]
  })
}

/** Build one chronological column per teaching day, including occupied weekend days. */
function weekTable(days: Date[], items: PlannerItem[], compact: boolean, keepColumns: boolean): Content {
  const columns = days.map(day => ({ day, entries: eventsForDate(items, day) }))
    .filter(({ entries }, i) => keepColumns || i < 5 || entries.length)
  const header: TableCell[] = columns.map(({ day }) => ({
    stack: [
      { text: formatDate(day, { weekday: 'long' }).toLocaleUpperCase('fr'), bold: true, color: muted, fontSize: 8, characterSpacing: 1 },
      { text: String(day.getDate()), font: 'Display', fontSize: compact ? 18 : 20 }
    ],
    fillColor: foam
  }))
  // Align nearby bell times across classes without dedicating a row to every minute.
  const byHour = Array.from({ length: 24 }, () => columns.map((): TableCell[] => []))
  let keepRowsTogether = true
  for (const [column, { day, entries }] of columns.entries()) {
    for (const item of entries) {
      const hours = eventHours(item, day)
      const metadata = details(item)
      // pdfmake cannot split an oversized "unbreakable" row across sheets.
      const label = item.data.title + metadata
      if (label.length > 300 || /[\r\n]/.test(label)) keepRowsTogether = false
      byHour[Number(hours.slice(0, 2))]![column]!.push({
        stack: [
          { text: hours, color: crema, bold: true, fontSize: 9 },
          { text: item.data.title, bold: true, fontSize: 11, margin: [0, compact ? 1 : 2, 0, 1] },
          { text: metadata, color: muted, fontSize: 9 }
        ]
      })
    }
  }
  const rows = byHour.flatMap(hour => Array.from(
    { length: Math.max(...hour.map(cell => cell.length)) },
    (_, i) => hour.map(cell => cell[i] ?? '')
  ))
  if (!rows.length) rows.push([{ text: 'Aucun événement cette semaine.', color: muted, colSpan: columns.length }, ...Array<string>(columns.length - 1).fill('')])
  return {
    table: {
      widths: columns.map(() => '*'),
      headerRows: 1,
      dontBreakRows: keepRowsTogether,
      body: [header, ...rows]
    },
    layout: {
      fillColor: i => i > 0 && i % 2 === 0 ? paper : null,
      hLineWidth: i => i === 1 ? 1 : 0.5,
      hLineColor: i => i === 1 ? caramel : line,
      vLineWidth: () => 0.5,
      vLineColor: () => line,
      paddingLeft: () => compact ? 5 : 7,
      paddingRight: () => compact ? 5 : 7,
      paddingTop: () => compact ? 4 : 6,
      paddingBottom: () => compact ? 4 : 6
    }
  }
}

/** Export the filtered agenda, tightening spacing only when it saves the second sheet. */
export async function createAgendaPdf(range: 'day' | 'week', day: Date, items: PlannerItem[], filter: string, weekColumns?: Date[]) {
  const [{ default: pdf }, { default: fonts }] = await Promise.all([
    import('pdfmake/build/pdfmake.min'), import('pdfmake/build/vfs_fonts')
  ])
  const fontFile = 'dm-serif-text.woff'
  pdf.addVirtualFileSystem({ ...fonts, [fontFile]: displayFont.split(',')[1]! })
  pdf.addFonts({ Display: { normal: fontFile } })

  const week = range === 'week', days = weekColumns ?? weekDays(day)
  const date = week
    // The embedded fonts have no thin space, which Intl puts around the dash of a range.
    ? new Intl.DateTimeFormat('fr-FR', { dateStyle: 'long' }).formatRange(days[0]!, days.at(-1)!).replace(/\u2009/g, ' ')
    : formatDate(day, { dateStyle: 'full' })
  const period = date.charAt(0).toLocaleUpperCase('fr') + date.slice(1)
  const title = week ? 'Agenda de la semaine' : 'Agenda du jour'

  async function render(compact: boolean) {
    const side = compact ? 27 : 35
    let pages = 0
    const document: TDocumentDefinitions = {
      info: { title: title + ' · ' + period, author: 'Café Latte' },
      pageSize: 'A4',
      pageOrientation: week ? 'landscape' : 'portrait',
      pageMargins: [side, compact ? 22 : 32, side, 34],
      defaultStyle: {
        fontSize: compact ? 10 : 10.5,
        color: ink,
        lineHeight: compact ? 1 : 1.1
      },
      footer: (page, total) => {
        pages = total
        return {
          columns: [
            { text: title + '  ·  ' + period },
            { text: page + ' / ' + total, alignment: 'right', width: 'auto' }
          ],
          color: muted,
          fontSize: 8,
          margin: [side, 9]
        }
      },
      content: [
        {
          columns: [
            {
              stack: [
                { text: title.toLocaleUpperCase('fr'), bold: true, color: crema, characterSpacing: 1.4, fontSize: 8.5 },
                { text: period, font: 'Display', fontSize: compact ? 25 : 29, margin: [0, 3, 0, 0] },
                ...(filter ? [{ text: filter, color: muted, fontSize: 10 }] : [])
              ]
            },
            { svg: signature, width: 77, fit: [77, 19], margin: [0, 2, 0, 0] }
          ],
          margin: [0, 0, 0, compact ? 9 : 15]
        },
        ...(week ? [weekTable(days, items, compact, !!weekColumns)] : dayContent(day, items, compact))
      ]
    }
    const output = pdf.createPdf(document)
    await output.getBuffer()
    return { output, pages }
  }

  let result = await render(false)
  if (result.pages === 2) {
    const compact = await render(true)
    if (compact.pages === 1) result = compact
  }
  const name = 'cafe-latte-' + (week ? 'semaine-' : 'jour-') + dateKey(week ? days[0]! : day) + '.pdf'
  return new File([await result.output.getBlob()], name, { type: 'application/pdf' })
}
