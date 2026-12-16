import test from 'node:test'
import assert from 'node:assert/strict'
import { readCalendar, matchCalendar, mergeLesson } from '../shared/calendar.ts'
import { classifyAbsentLessons } from '../server/utils/journal-observation.ts'
import type { Database } from '../server/utils/platform-types.ts'
import { blocksOf } from '../shared/journal-blocks.ts'
import { timetableNotice, validateItem, type ItemData } from '../shared/planner.ts'
import { timetableStatus } from '../shared/timetable-status.ts'

const now = new Date('2026-03-01T00:00:00Z')
const event = (...lines: string[]) => ['BEGIN:VEVENT', ...lines, 'END:VEVENT'].join('\r\n')
const calendar = (...events: string[]) =>
  ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Cafe Latte//FR', ...events, 'END:VCALENDAR'].join('\r\n')
test('série Europe/Paris, changement d’heure, exception déplacée et exclusion', async () => {
  const feed = calendar(
    event(
      'UID:classe',
      'SUMMARY:Maths',
      'DTSTART;TZID=Europe/Paris:20260323T090000',
      'DTEND;TZID=Europe/Paris:20260323T100000',
      'RRULE:FREQ=WEEKLY;COUNT=4',
      'EXDATE;TZID=Europe/Paris:20260406T090000'
    ),
    event(
      'UID:classe',
      'RECURRENCE-ID;TZID=Europe/Paris:20260413T090000',
      'DTSTART;TZID=Europe/Paris:20260414T090000',
      'DTEND;TZID=Europe/Paris:20260414T100000',
      'SUMMARY:Algèbre'
    )
  )
  const rows = await readCalendar(feed, { now })
  assert.deepEqual(
    rows.map(e => e.data.start),
    ['2026-03-23T08:00:00.000Z', '2026-03-30T07:00:00.000Z', '2026-04-14T07:00:00.000Z']
  )
  assert.deepEqual(
    rows.map(e => validateItem(e.data)),
    [undefined, undefined, undefined]
  )
  const changed = await readCalendar(feed.replace('20260414T090000', '20260414T093000'), { now })
  assert.equal(rows[2]!.id, changed[2]!.id)
  assert.deepEqual(rows.map(row => timetableNotice(row.data)), ['', '', 'Cours déplacé'])
})

test('une exception annulée sans DTSTART garde le créneau et la matière de la série', async () => {
  const rows = await readCalendar(calendar(
    event('UID:Cours-1', 'SUMMARY:Maths', 'DTSTART:20260323T090000Z', 'DTEND:20260323T100000Z', 'RRULE:FREQ=WEEKLY;COUNT=2'),
    event('UID:Cours-1', 'RECURRENCE-ID:20260330T090000Z', 'STATUS:CANCELLED')
  ), { now })
  assert.equal(rows[0]!.data.sourceStatus, 'active')
  assert.equal(rows[1]!.data.title, 'Maths')
  assert.equal(rows[1]!.data.start, '2026-03-30T09:00:00.000Z')
  assert.equal(rows[1]!.data.end, '2026-03-30T10:00:00.000Z')
  assert.equal(rows[1]!.data.sourceStatus, 'cancelled')
})

test('les mentions PRONOTE suivent la séance lors du rafraîchissement, indépendamment du cahier', async () => {
  const fromExport = async (summary: string, description: string, uid = 'Cours-2') => (await readCalendar(calendar(
    event('UID:' + uid, 'SUMMARY:' + summary, 'DESCRIPTION:' + description, 'DTSTART:20260318T130000Z')
  ), { now }))[0]!
  const first = await fromExport('Cours annulé : Maths', 'Cours annulé\\nClasse : 4D')
  assert.equal(first.data.sourceStatus, 'cancelled')
  assert.equal(first.data.title, 'Maths')
  assert.equal(timetableNotice(first.data), 'Cours annulé')
  const legacy = {
    ...first.data, title: 'Cours annulé : Maths', sourceStatus: 'active', sourceStatusLabel: undefined
  }
  const saved = { ...mergeLesson(undefined, legacy), content: 'Préparation locale', fromFeed: true }
  const [updated] = matchCalendar([await fromExport('Reporté : Maths', 'Reporté\\nClasse : 4D', 'Cours-3')], [
    { id: first.id, revision: 2, deleted: false, data: saved }
  ])
  assert.equal(updated!.id, first.id)
  const moved = mergeLesson(saved, updated!.data, true)
  assert.equal(timetableNotice(moved), 'Reporté')
  assert.equal(moved.content, 'Préparation locale')
  const normal = await fromExport('Maths', '<strong>Contenu :</strong>Expliquer le cours annulé.')
  assert.equal(timetableNotice(mergeLesson(moved, normal.data, true)), '')
  assert.equal(timetableNotice({ ...moved, sourceStatus: 'absent' }), 'À vérifier')
  assert.equal((await fromExport('Calcul : fractions', 'Classe : 5A')).data.title, 'Calcul : fractions')
  assert.equal(timetableNotice(timetableStatus('Salle modifiée')), 'Salle modifiée')
  assert.equal(timetableNotice(timetableStatus('Classe absente', true)), 'Cours annulé · Classe absente')
})

test('un remplacement superposé retrouve les deux fiches quand PRONOTE renouvelle les UID', async () => {
  const read = (suffix: string) => readCalendar(calendar(...['Cours annulé', 'Cours remplacé'].map((label, n) => event(
    'UID:Cours-' + n + suffix, 'DTSTART:20260318T130000Z', 'SUMMARY:Maths', 'CATEGORIES:Cours - ' + label
  ))), { now })
  const first = await read('A')
  const saved = first.map(row => ({
    id: row.id, revision: 1, deleted: false, data: { ...mergeLesson(undefined, row.data), fromFeed: true }
  }))
  const next = matchCalendar((await read('B')).reverse(), saved)
  assert.deepEqual(next.map(row => [row.id, timetableNotice(row.data)]), [
    [first[1]!.id, 'Cours remplacé'], [first[0]!.id, 'Cours annulé']
  ])
})
test('le réimport conserve le cahier et actualise la salle', async () => {
  const feed = calendar(
    event(
      'UID:cours-14',
      'SUMMARY:Calcul',
      'DTSTART:20260318T130000Z',
      'DTEND:20260318T140000Z',
      'LOCATION:A12'
    )
  )
  const [old] = await readCalendar(feed, { now })
  const [current] = await readCalendar(feed.replace('LOCATION:A12', 'LOCATION:B14'), { now })
  const edited = {
    ...mergeLesson(undefined, old!.data),
    title: 'Calcul mental',
    content: 'Fractions',
    homework: 'Exercice 7'
  }
  const merged = mergeLesson(edited, current!.data)
  assert.equal(merged.title, 'Calcul mental')
  assert.equal(merged.content, 'Fractions')
  assert.equal(merged.location, 'B14')
  assert.equal(merged.homework, 'Exercice 7')
  assert.equal(JSON.stringify(mergeLesson(merged, current!.data)), JSON.stringify(merged))
})
test('le flux PRONOTE rétablit le créneau de référence en conservant le cahier et la préparation', async () => {
  const [lesson] = await readCalendar(calendar(event(
    'UID:cours-14', 'SUMMARY:Mathématiques', 'DTSTART:20260318T130000Z', 'DTEND:20260318T140000Z',
    'LOCATION:B14', 'DESCRIPTION:Classe : 4D'
  )), { now })
  const source = lesson!.data
  const edited = {
    ...mergeLesson(undefined, source),
    title: 'Ancien intitulé',
    start: '2026-03-18T11:00:00Z',
    end: '2026-03-18T12:00:00Z',
    group: 'Ancienne classe',
    location: 'A12',
    lessonTitle: 'Calcul littéral',
    reminderMinutes: 15,
    todos: [{ id: '1', text: 'Compas', done: false }]
  }
  const merged = mergeLesson(edited, source, true)
  for (const key of ['title', 'start', 'end', 'location', 'group']) {
    assert.equal(merged[key], source[key])
  }
  assert.equal(merged.lessonTitle, edited.lessonTitle)
  assert.deepEqual(merged.todos, edited.todos)
  assert.equal(merged.reminderMinutes, 15)
  assert.deepEqual(mergeLesson(merged, source, true), merged)
  assert.equal(mergeLesson(merged, { ...source, group: undefined }, true).group, undefined)
})

test('la validation refuse un minuteur négatif et un cours sans date', () => {
  assert.ok(
    validateItem({
      kind: 'board',
      title: 'Test',
      layout: {
        columns: 2,
        widgets: [{ id: 'x', type: 'timer', minutes: -1 }]
      }
    })
  )
  assert.ok(validateItem({ kind: 'lesson', title: 'Cours' }))
})

test('un premier import iCal retrouve le cours déjà créé depuis le cahier, même après déplacement', async () => {
  const [lesson] = await readCalendar(
    calendar(event('UID:prof', 'SUMMARY:MATHEMATIQUES · 5B', 'DTSTART:20260318T130000Z')),
    { now }
  )
  const row = {
    id: 'existing',
    revision: 2,
    deleted: false,
    data: {
      kind: 'lesson' as const,
      teacherSubject: 'Mathématiques',
      title: 'Fractions',
      start: lesson!.data.start,
      content: 'Les quotients'
    }
  }
  assert.equal(matchCalendar([lesson!], [row])[0]!.id, row.id)
  const saved = { ...row, data: mergeLesson(row.data, lesson!.data) }
  const moved = {
    ...lesson!,
    data: {
      ...lesson!.data,
      title: 'Nouvelle salle',
      start: '2026-03-19T13:00:00Z'
    }
  }
  assert.equal(matchCalendar([moved], [saved])[0]!.id, row.id)
  const simultaneous = {
    ...lesson!,
    id: 'other',
    data: {
      ...lesson!.data,
      sourceId: 'other'
    }
  }
  assert.deepEqual(matchCalendar([lesson!, simultaneous], [row]), [lesson!, simultaneous])
})

test('le flux professeur remplit le cahier et sépare le travail donné du travail dû', async () => {
  const desc = [
    'Matière : Maths',
    'Classe : 5B',
    '<strong>Fractions :',
    '</strong><div>Comparer &amp; simplifier.</div>',
    '<strong>Donné le 04/03/2026 :',
    '</strong><div>À rendre ce jour</div>',
    '<strong>Pour le 23/03/2026 :',
    '</strong><div>Exercice 7<br>Justifier</div>',
    'Accompagnant : Personnel'
  ].join('\\n')
  const [lesson] = await readCalendar(
    calendar(
      event(
        'UID:Cours-1',
        'CATEGORIES:Cours',
        'SUMMARY:Maths',
        'DTSTART:20260318T130000Z',
        'DESCRIPTION:' + desc
      )
    ),
    { now }
  )
  const original = mergeLesson(undefined, lesson!.data)
  assert.equal(original.lessonTitle, 'Fractions')
  assert.equal(original.content, 'Comparer & simplifier.')
  assert.deepEqual(original.assignments, [{ text: 'Exercice 7\nJustifier', due: '23/03/2026' }])
  const changed = {
    ...lesson!.data,
    sourceDescription: desc.replaceAll('\\n', '\n').replace('Comparer', 'Additionner')
  }
  assert.match(mergeLesson(original, changed).content!, /Additionner/)
  const draft = {
    ...original,
    content: 'Ma préparation',
    assignments: [],
    homework: ''
  }
  const merged = mergeLesson(draft, changed)
  assert.equal(merged.content, 'Ma préparation')
  assert.deepEqual(merged.assignments, [])
})

test('les accompagnants de l’emploi du temps restent hors des devoirs et des documents', () => {
  const source = {
    kind: 'lesson' as const,
    title: 'Maths',
    sourceDescription: [
      '<strong>Pour le 20/11 :</strong><div>Relire le chapitre.<br></div>Accompagnant : A.',
      '<strong>Pour le 23/11 :</strong><div>Préparer la sortie.',
      'Accompagnants : préciser leur rôle.</div>Fiche.pdf',
      '  Accompagnants&nbsp;: A., B.',
      '<strong>Pour le 24/11 :</strong><div><br></div>Accompagnants : A., B.'
    ].join('\n')
  }
  const saved = mergeLesson(undefined, source)
  assert.deepEqual(saved.assignments, [
    { text: 'Relire le chapitre.', due: '20/11' },
    { text: 'Préparer la sortie.\nAccompagnants : préciser leur rôle.', due: '23/11' }
  ])
  assert.equal(saved.homework, 'Relire le chapitre.\n\nPréparer la sortie.\nAccompagnants : préciser leur rôle.')
  assert.deepEqual(saved.attachments, [{ label: 'Fiche.pdf', providerName: 'Fiche.pdf' }])
})

test('le réimport répare les devoirs déjà enregistrés et respecte les modifications du professeur', () => {
  const source = {
    kind: 'lesson' as const,
    title: 'Maths',
    sourceId: 'Cours-1',
    sourceStatus: 'active',
    sourceDescription: '<strong>Pour le 23/11 :</strong><div>Terminer le pixel-art.</div>Accompagnants : A., B.'
  }
  const current = mergeLesson(undefined, source)
  const oldText = 'Terminer le pixel-art.\nAccompagnants : A., B.'
  const cached = {
    ...current,
    content: 'Ma préparation',
    assignments: [{ text: oldText, due: '23/11' }],
    homework: oldText
  }
  const repaired = mergeLesson(cached, source)
  assert.deepEqual(repaired.assignments, [{ text: 'Terminer le pixel-art.', due: '23/11' }])
  assert.equal(repaired.homework, 'Terminer le pixel-art.')
  assert.equal(repaired.content, 'Ma préparation')
  assert.deepEqual(mergeLesson(repaired, source), repaired)
  assert.deepEqual(mergeLesson({ ...cached, assignments: undefined }, source), repaired)
  for (const assignments of [[], [{ text: 'Ma consigne', due: '24/11' }]]) {
    const edited = {
      ...cached,
      assignments,
      homework: assignments.map(row => row.text).join('\n\n')
    }
    assert.deepEqual(mergeLesson(edited, source), edited)
  }
})

test('le calendrier distingue les cours, les conseils de l’EDT et les événements de communication', async () => {
  const entries = [
    ['Cours-1', 'Cours', 'Maths'],
    ['Conseil-1', 'Conseils de classe', '5B'],
    ['Evenement-2', 'Agenda', 'Conseil de classe'],
    ['Evenement-4', 'Conseils de classe', '5B'],
    ['Ferie-3', '', 'Jour férié'],
    ['custom-id', '', 'Cours importé']
  ]
  const result = await readCalendar(
    calendar(
      ...entries.map(([uid, category, title]) =>
        event('UID:' + uid, 'SUMMARY:' + title, 'CATEGORIES:' + category, 'DTSTART:20260318T130000Z')
      )
    ),
    { now }
  )
  assert.deepEqual(
    result.map(i => i.data.sourceCalendarKind),
    ['lesson', 'council', 'excluded', 'excluded', 'excluded', undefined]
  )
})

test('le code UAI conserve les zéros et les portails personnalisés restent utilisables', async () => {
  const { schoolPortalInput } = await import('../shared/pronote-portal.ts')
  assert.equal(
    schoolPortalInput(' 0000001A '),
    'https://0000001a.index-education.net/pronote/professeur.html'
  )
  assert.equal(
    schoolPortalInput('https://college.example/professeur.html'),
    'https://college.example/professeur.html'
  )
  assert.equal(schoolPortalInput('0000001A/../'), '0000001A/../')
})

test('le titre, les documents, le masquage et une mise en forme personnelle survivent au réimport', () => {
  const description = '<strong>Scratch : TP 1 :</strong><div>Comparer <em>deux figures</em>.</div><div><a href="Fiche.pdf">Fiche.pdf</a></div>'
  const source = {
    kind: 'lesson' as const,
    title: 'Maths',
    sourceId: 'cours-1',
    sourceDescription: description
  }
  const first = mergeLesson(undefined, source)
  assert.equal(first.lessonTitle, 'Scratch : TP 1')
  assert.equal(first.content, 'Comparer deux figures.')
  assert.deepEqual(first.attachments, [{ label: 'Fiche.pdf', providerName: 'Fiche.pdf' }])
  assert.ok(first.contentOps?.some(op => op.attributes?.italic && op.insert === 'deux figures'))
  const legacy = {
    ...first,
    lessonTitle: undefined,
    contentOps: undefined,
    content: 'Scratch : TP 1\nComparer deux figures.\nFiche.pdf'
  }
  assert.equal(mergeLesson(legacy, source).content, first.content)
  const edited = {
    ...first,
    hidden: true,
    attachments: [],
    contentOps: [{
      insert: first.content!,
      attributes: {
        bold: true as const
      }
    }, { insert: '\n' }]
  }
  const refreshed = mergeLesson(edited, { ...source, sourceDescription: description.replace('deux', 'trois') })
  assert.deepEqual(refreshed.contentOps, edited.contentOps)
  assert.equal(refreshed.content, edited.content)
  assert.deepEqual(refreshed.attachments, [])
  assert.equal(refreshed.hidden, true)
})

test('une adresse HTTP explicite ouvre la pièce jointe, un lien dans une phrase garde son libellé', async () => {
  const { readFragment, documentText } = await import('../shared/lesson-document.ts')
  const source = readFragment('<p>Lire <a href="https://example.org/cours">le chapitre</a> avant mardi.</p>')
  assert.equal(documentText(source.ops), 'Lire le chapitre avant mardi.')
  assert.equal(source.attachments[0]?.url, 'https://example.org/cours')
  const [lesson] = await readCalendar(calendar(event('UID:Cours-1', 'SUMMARY:Maths', 'DTSTART:20260318T130000Z',
    'DESCRIPTION:<strong>TP :</strong><div><a href="Fiche.pdf">Fiche.pdf</a></div>',
    'X-ALT-DESC;FMTTYPE=text/html:<div><a href="https://example.org/fiche.pdf">Fiche.pdf</a></div>')), { now })
  assert.deepEqual(mergeLesson(undefined, lesson!.data).attachments, [{ label: 'Fiche.pdf', url: 'https://example.org/fiche.pdf' }])
})

test('le QR professeur exige une adresse de l’espace professeur et deux champs de liaison', async () => {
  const { teacherQr } = await import('../shared/teacher-qr.ts')
  const qr = {
    url: 'https://ecole.index-education.net/pronote/mobile.professeur.html',
    login: 'fixture',
    jeton: 'fixture'
  }
  assert.deepEqual(teacherQr(JSON.stringify(qr)), qr)
  for (const url of [qr.url.replace('professeur', 'eleve'), qr.url.replace('https:', 'http:'), qr.url + '?secret=fixture']) {
    assert.throws(() => teacherQr({ ...qr, url }))
  }
  assert.throws(() => teacherQr({ url: qr.url }))
})

test('les fichiers placés après le texte enrichi migrent dans les documents de la séance', async () => {
  const { calendarJournal } = await import('../shared/pronote-calendar.ts')
  const source = {
    kind: 'lesson' as const,
    title: 'Mathématiques',
    sourceId: 'cours-documents',
    sourceDescription: '<strong>Fractions :</strong><div><b>Activité :</b> comparer les réglettes.</div>Réglettes.pdf\nCours complété.pdf\nCours.pdf\n\n<strong>Donné le 18/11 :</strong><div>Lire la page 4.</div>Autre.pdf'
  }
  const before = calendarJournal(source.sourceDescription, false)!
  const cached = {
    ...mergeLesson(undefined, source),
    content: before.content,
    contentOps: before.ops,
    attachments: []
  }
  const updated = mergeLesson(cached, source)
  assert.equal(updated.content, 'Activité : comparer les réglettes.')
  assert.deepEqual(updated.attachments?.map(a => a.providerName), ['Réglettes.pdf', 'Cours complété.pdf', 'Cours.pdf'])
  assert.deepEqual(mergeLesson(updated, source), updated)
  const personal = {
    ...updated,
    content: 'Ma préparation',
    contentOps: [{ insert: 'Ma préparation\n' }],
    attachments: []
  }
  assert.deepEqual(mergeLesson(personal, source), personal)
  const inText = calendarJournal('<strong>Contenu :</strong><div>Ouvrir Cours.pdf</div>')!
  assert.equal(inText.content, 'Ouvrir Cours.pdf')
  assert.deepEqual(inText.attachments, [])
})

test('le calendrier remplace ensemble le titre, le texte et les documents sans compléter un brouillon avec des pièces étrangères', () => {
  const source = {
    kind: 'lesson' as const, title: 'Maths',
    sourceDescription: '<strong>Solides :</strong><div>Interrogation</div>'
  }
  const first = mergeLesson(undefined, source)
  const gap = mergeLesson(first, { ...source, sourceDescription: '' }, true)
  const update = {
    ...source, sourceDescription: '<strong>Construction :</strong><div>Tracer la figure.</div>Modèle.pdf\n<strong>Pour le 18/12 :</strong><div>Finir</div>'
  }
  const refreshed = mergeLesson(gap, update, true)
  assert.equal(refreshed.lessonTitle, 'Construction')
  assert.equal(refreshed.content, 'Tracer la figure.')
  assert.deepEqual(refreshed.attachments, [{ label: 'Modèle.pdf', providerName: 'Modèle.pdf' }])
  for (const draft of [
    { ...gap, lessonTitle: 'Mon titre' },
    { ...gap, content: 'Mon activité' },
    { ...gap, contentOps: [{ insert: 'Interrogation', attributes: { bold: true as const } }, { insert: '\n' }] },
    { ...gap, attachments: [{ label: 'Préparation', url: 'https://example.org/prepa' }] }
  ]) {
    const merged = mergeLesson(draft, update, true)
    assert.equal(merged.lessonTitle, draft.lessonTitle)
    assert.equal(merged.content, draft.content)
    assert.deepEqual(merged.contentOps, draft.contentOps)
    assert.deepEqual(merged.attachments, draft.attachments)
    assert.equal(merged.homework, 'Finir')
    assert.deepEqual(mergeLesson(merged, update, true), merged)
  }
})

test('le calendrier actualise un bloc identifié et conserve les blocs et pièces du cahier natif', () => {
  const source = {
    kind: 'lesson' as const,
    title: 'Maths',
    sourceDescription:
    '<strong>Fractions :</strong><div>Avant</div>\n<strong>Pour le 24/11/2026 :</strong><div>Exercice</div>'
  }
  const item = {
    ...mergeLesson(undefined, source),
    nativeJournalRead: true,
    contentId: 'bloc',
    additionalContents: [],
    assignments: [{ id: 'devoir', text: 'Exercice', due: '24/11/2026', attachments: [{ label: 'Énoncé', providerName: 'Énoncé' }] }]
  }
  const update = { ...source, sourceDescription: source.sourceDescription.replace('Avant', 'Après').replace('24/11', '26/11') }
  const merged = mergeLesson(item, update)
  assert.equal(merged.content, 'Après')
  assert.equal(merged.contentId, 'bloc')
  assert.deepEqual(merged.assignments, [{ ...item.assignments[0], due: '26/11/2026' }])
  const multi = { ...item, additionalContents: [{ id: 'suite', title: 'Suite', ops: [{ insert: 'Fin\n' }], attachments: [] }] }
  assert.equal(mergeLesson(multi, update).content, 'Avant')
  assert.deepEqual(mergeLesson(multi, update).additionalContents, multi.additionalContents)
})

test('le masquage distingue le cahier importé, ses fichiers et les modifications personnelles', async () => {
  const initial = mergeLesson(undefined, {
    kind: 'lesson', title: 'Maths', sourceDescription: '<strong>Figures :</strong><div>Tracer.</div>',
    sourceAttachments: [{ label: 'Modèle', url: 'https://example.org/figure' }]
  })
  const native = { ...initial, contentId: 'bloc', nativeJournalRead: true }
  const link = { field: 'content', native_base: JSON.stringify(blocksOf(native)), conflict: 0 }
  const entries: { id: string, data: ItemData }[] = [
    { id: 'import', data: { ...initial } },
    { id: 'native', data: { ...native } },
    { id: 'conflict', data: { ...native } },
    { id: 'file', data: { ...native, attachments: [] } },
    { id: 'removed', data: { kind: 'lesson', title: 'Maths' } },
    { id: 'text', data: { ...initial, lessonTitle: 'Préparation' } },
    { id: 'link', data: { ...initial, attachments: [{ label: 'Autre', url: 'https://example.org' }] } },
    { id: 'homework', data: { ...initial, homework: 'Lire.', assignments: [{ text: 'Lire.' }] } },
    { id: 'legacy', data: { ...initial, assignments: [{ text: 'Consigne' }] } },
    { id: 'tasks', data: { ...native, todos: [{ id: '1', text: 'Préparer', done: false }] } },
    { id: 'category', data: { ...initial, plannedCategory: 'Cours' } }
  ]
  let reads = 0
  const db = {
    async rows() {
      reads++
      return ['native', 'conflict', 'file', 'removed'].map(id => ({ ...link, item_id: id, conflict: Number(id === 'conflict') }))
    }
  } as Database
  await classifyAbsentLessons(db, 'teacher@example.invalid', entries)
  assert.equal(reads, 1)
  assert.deepEqual(entries.filter(row => row.data.hiddenByAbsence).map(row => row.id), ['import', 'native'])
})
