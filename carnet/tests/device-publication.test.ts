import assert from 'node:assert/strict'
import { eventContent, pastedEntry } from '../app/utils/event-content.ts'
import { libraryResources } from '../server/pronote/document-library.ts'
import test from 'node:test'
import {
  createSessionHandle,
  saveTeacherLessonJournal,
  teacherJournalCategories,
  teacherLessonJournal
} from '../server/pronote/pawnote.ts'
import {
  changeDeviceCategory, deviceJournalPage, hasPriorJournal, journalSlot, recordJournalRead, reviewJournalPage, schoolCategories
} from '../server/pronote/device-journal.ts'
import {
  draftSection,
  publicationDate,
  publicationMatches,
  publishesOtherDrafts,
  publishSection,
  readSection,
  sectionChange
} from '../server/pronote/journal-parts.ts'
import { reconcileNativeParts } from '../server/utils/journal-observation.ts'
import { journalDifferences } from '../server/pronote/journal-differences.ts'
import { mergeLesson } from '../shared/calendar.ts'
import { needsJournalReview } from '../shared/pronote-calendar.ts'
import { documentHtml, documentText, plainDocument, readFragment, validDocument } from '../shared/lesson-document.ts'
import { lessonCategoryKey } from '../shared/lesson-categories.ts'
import { blocksOf, type JournalBlock } from '../shared/journal-blocks.ts'
import type { Assignment } from '../shared/assignments.ts'

const typed = (V: unknown, _T = 24) => ({ _T, V })
const course = { id: 'course', kind: 3 }, courseRef = typed({ N: course.id })
const date = typed('23/11/2026 0:0:0', 7)
const original = {
  N: 'block',
  L: 'Proportionnalité',
  descriptif: typed('<p>Avant</p>', 21),
  categorie: typed({ N: 'tp', L: 'TP' }),
  ListePieceJointe: typed([{ N: 'document', G: 1, L: 'Fiche.pdf' }])
}
const homework = {
  N: 'ex',
  cours: courseRef,
  PourLe: date,
  estProfDuCours: true,
  estPourTous: true,
  descriptif: typed('<p>Exercice 1</p>', 21),
  genreRendu: 1,
  duree: 5,
  niveauDifficulte: 2
}
const fixture = (contents: unknown[], work: unknown[] = [], extra = {}) => ({
  N: 'journal',
  cours: courseRef,
  verrouille: false,
  commentairePrive: 'Note personnelle',
  datePublication: date,
  listeContenus: typed(contents),
  ListeTravailAFaire: typed(work),
  ...extra
})
const response = (journal: ReturnType<typeof fixture>) =>
  ({ DateTravailAFaire: date, listeCahiersDeTexte: typed([journal]) })
const read = (j: ReturnType<typeof fixture>) => deviceJournalPage(response(j), course.id)!

test('la comparaison distingue une mise en forme et deux liens portant le même nom', () => {
  const block = { title: 'Cours', ops: plainDocument('Triangles'), attachments: [{ label: 'Fiche', url: 'https://exemple.fr/a' }] }
  const local = { ...block, ops: readFragment('<p><b>Triangles</b></p>').ops, attachments: [{ label: 'Fiche', url: 'https://exemple.fr/b' }] }
  const rows = journalDifferences('content', [local], [block])
  assert.deepEqual(rows.map(row => row.label), ['Mise en forme', 'Document 1 · Destination'])
  assert.deepEqual(rows[1], { label: 'Document 1 · Destination', local: 'https://exemple.fr/b', remote: 'https://exemple.fr/a' })
  assert.deepEqual(journalDifferences('homework', [{ text: 'Lire', due: '2026-12-08' }], [{ text: 'Lire', due: '08/12/2026' }]), [])
})

test('un export intermédiaire sans cahier ne transforme pas un ancien import en brouillon', () => {
  const source = {
    kind: 'lesson' as const, title: 'Mathématiques',
    sourceDescription: '<strong>Solides : Interrogation :</strong><div>Ancienne consigne</div>Solides.pdf'
  }
  const first = mergeLesson(undefined, source)
  const gap = { ...source, sourceDescription: 'Classes : 4D', location: 'Salle 2' }
  const missing = mergeLesson(first, gap, true)
  assert.equal(missing.location, gap.location)
  assert.equal(missing.sourceDescription, gap.sourceDescription)
  assert.deepEqual(missing.attachments, first.attachments)
  assert.deepEqual(mergeLesson(missing, gap, true), missing)
  assert.ok(hasPriorJournal(missing))

  const next = {
    ...source, sourceDescription: '<strong>Construction :</strong><div>Tracer la figure.</div><a href="fiche">Modèle</a>'
  }
  const updated = mergeLesson(missing, next, true)
  assert.deepEqual(updated, mergeLesson(first, next, true))
  assert.equal(updated.lessonTitle, 'Construction')
  assert.equal(updated.content, 'Tracer la figure.')
  assert.deepEqual(updated.attachments, [{ label: 'Modèle', providerName: 'Modèle' }])

  const remote = [{
    id: 'nouveau', title: 'Construction', ops: plainDocument('Tracer la figure.'),
    attachments: [{ label: 'Modèle', libraryId: 'ref', url: 'https://example.org/figure' }]
  }]
  for (const local of [missing, updated]) {
    const observed = reconcileNativeParts(local, 'content', remote)
    assert.equal(observed.state, 'equal')
    assert.equal(observed.data.lessonTitle, 'Construction')
    assert.equal(observed.data.content, 'Tracer la figure.')
    assert.deepEqual(observed.data.attachments, remote[0]!.attachments)
  }
})

test('après une lecture native, un changement de support attend la relecture du bloc entier', () => {
  const source = {
    kind: 'lesson' as const, title: 'Mathématiques',
    sourceDescription: '<strong>Exercice :</strong><p>Construire.</p>Plan.pdf',
    sourceAttachments: [{ label: 'Plan.pdf', url: 'https://example.org/plan' }]
  }
  const first = mergeLesson(undefined, source)
  const initial = [{
    id: 'initial', title: 'Exercice', ops: plainDocument('Construire.'),
    attachments: [{ label: 'Plan.pdf', libraryId: 'ref', url: 'https://example.org/plan' }]
  }]
  const read = reconcileNativeParts(first, 'content', initial)
  assert.equal(read.state, 'equal')
  assert.deepEqual(read.data.attachments, initial[0]!.attachments)
  const data = { ...read.data, nativeJournalRead: true, fromFeed: true, schoolId: 'college' }
  const link = { base: 'Construire.', native_base: JSON.stringify(read.common) }
  const next = {
    ...source, sourceDescription: '<strong>Correction :</strong><p>Vérifier.</p>Corrigé.pdf', sourceAttachments: []
  }
  const changed = mergeLesson(data, next, true)
  assert.equal(changed.journalRefreshNeeded, true)
  assert.equal(changed.lessonTitle, data.lessonTitle)
  assert.equal(changed.content, data.content)
  assert.deepEqual(changed.attachments, data.attachments)
  assert.deepEqual(mergeLesson(changed, next, true), changed)
  assert.equal(mergeLesson(data, { ...source, location: 'Salle 2' }, true).journalRefreshNeeded, undefined)
  const remote = [{
    id: 'autre', title: 'Correction', ops: plainDocument('Vérifier.'),
    attachments: [{ label: 'Corrigé.pdf', libraryId: 'corrige', url: 'https://example.org/corrige' }]
  }]
  const result = reconcileNativeParts(changed, 'content', remote, link)
  assert.equal(result.state, 'pulled')
  assert.equal(result.data.journalRefreshNeeded, undefined)
  assert.equal(result.data.lessonTitle, 'Correction')
  assert.equal(result.data.content, 'Vérifier.')
  assert.deepEqual(result.data.attachments, remote[0]!.attachments)
  assert.deepEqual(mergeLesson(result.data, next, true), result.data)

  const draft = { ...data, lessonTitle: 'Mon brouillon' }
  const conflict = reconcileNativeParts(mergeLesson(draft, next, true), 'content', remote, link)
  assert.equal(conflict.state, 'conflict')
  assert.equal(conflict.data.lessonTitle, draft.lessonTitle)
  assert.deepEqual(conflict.data.attachments, draft.attachments)
  assert.equal(conflict.data.journalRefreshNeeded, undefined)
})

test('un texte reçu avant sa pièce jointe reste un changement PRONOTE et non une édition locale', () => {
  const source = { kind: 'lesson' as const, title: 'Maths', sourceDescription: '<strong>Solides :</strong><p>Évaluation.</p>' }
  const initial = [{ id: 'initial', title: 'Solides', ops: plainDocument('Évaluation.'), attachments: [] }]
  const read = reconcileNativeParts(mergeLesson(undefined, source), 'content', initial)
  const data = { ...read.data, nativeJournalRead: true, schoolId: 'college', fromFeed: true }
  const text = { ...source, sourceDescription: '<strong>Construction :</strong><p>Tracer.</p>' }
  const intermediate = mergeLesson(data, text, true)
  assert.equal(intermediate.journalRefreshNeeded, true)
  assert.equal(intermediate.lessonTitle, 'Solides')
  const update = mergeLesson(intermediate, { ...text, sourceDescription: text.sourceDescription + 'Modèle.pdf' }, true)
  const remote = [{
    id: 'nouveau', title: 'Construction', ops: plainDocument('Tracer.'),
    attachments: [{ label: 'Modèle.pdf', providerName: 'Modèle.pdf', libraryId: 'modele' }]
  }]
  const result = reconcileNativeParts(update, 'content', remote, { base: 'Évaluation.', native_base: JSON.stringify(read.common) })
  assert.equal(result.state, 'pulled')
  assert.equal(result.data.lessonTitle, 'Construction')
  assert.equal(result.data.content, 'Tracer.')
  assert.deepEqual(result.data.attachments, remote[0]!.attachments)
  assert.equal(result.data.journalRefreshNeeded, undefined)
})

test('la relecture du cahier corrige les sauts doublés entre paragraphes sans publier', () => {
  const labels = ['Exercice', 'Cours', 'Exercices']
  const paragraphs = labels.map(label => '<div><strong>' + label + ' :</strong> suite.</div>')
  const page = read(fixture([{ ...original, descriptif: typed(paragraphs.join('\r\n  '), 21) }]))
  const remote = readSection(page).content
  const ops = labels.flatMap(label => [{ insert: label + ' :', attributes: { bold: true as const } }, { insert: ' suite.\n' }])
  assert.deepEqual(remote[0]!.ops, ops)
  const oldOps = ops.map(op => ({ ...op }))
  oldOps[1]!.insert += '\n'
  oldOps[3]!.insert += '\n'
  const previous = { ...remote[0]!, ops: oldOps }
  const entry = {
    kind: 'lesson' as const, title: 'Mathématiques', contentId: previous.id, lessonTitle: previous.title,
    content: documentText(oldOps), contentOps: oldOps, attachments: previous.attachments
  }
  const link = { native_base: JSON.stringify([previous]), base: entry.content }
  const pulled = reconcileNativeParts(entry, 'content', remote, link)
  assert.equal(pulled.state, 'pulled')
  assert.equal(pulled.data.content, labels.map(label => label + ' : suite.').join('\n'))
  assert.deepEqual(sectionChange(page, 'content', pulled.common as JournalBlock[]).edits, [])

  const edited = { ...entry, content: 'Mon brouillon', contentOps: plainDocument('Mon brouillon') }
  assert.equal(reconcileNativeParts(edited, 'content', remote, link).data.content, 'Mon brouillon')
})

test('les lignes vides explicites et les espaces entre mots restent dans le texte du cahier', () => {
  for (const html of [
    '<p><b>Une</b> <i>phrase.</i></p>\n<p><br></p>\n<p>Suite.</p>',
    '<b>Une</b> <i>phrase.</i><br>\n<br>Suite.'
  ]) {
    const { ops } = readFragment(html)
    assert.equal(documentText(ops), 'Une phrase.\n\nSuite.')
    assert.deepEqual(readFragment(documentHtml(ops)).ops, ops)
  }
  assert.equal(documentText(readFragment('Une phrase.\n\nSuite.').ops), 'Une phrase.\n\nSuite.')
  assert.deepEqual(readFragment('<ul>\n<li>A</li>\n<li>B</li>\n</ul>').ops, readFragment('<ul><li>A</li><li>B</li></ul>').ops)
})

function publish(page: NonNullable<ReturnType<typeof deviceJournalPage>>, desired: JournalBlock[] | Assignment[], field: 'content' | 'homework',
  today: string, read: () => Promise<typeof page | undefined>, save: (edit: Record<string, unknown>) => Promise<unknown>) {
  return publishSection({
    page,
    desired,
    field,
    today,
    publishOn: 'immediate',
    read,
    save,
    whole: false,
    current: async () => true,
    upload: async () => assert.fail('aucun fichier à envoyer')
  })
}
const edited = (page: NonNullable<ReturnType<typeof deviceJournalPage>>) => [{ ...readSection(page).content[0]!, ops: plainDocument('Après < & >') }]

test('une correction de texte conserve les styles, le lien intégré et le PDF lors de la publication', async () => {
  const html = '  <div class="consigne" style="font-size: 12pt">Voir&nbsp;ci-dessous le <b>modèle</b>.</div>'
    + '<p><a href="https://exemple.fr/ci-dessous">Fiche ci-dessous</a></p>  '
  const block = { ...original, descriptif: typed(html, 21) }
  let page = read(fixture([block], [homework]))
  const desired = readSection(page).content
  desired[0]!.ops[0]!.insert = desired[0]!.ops[0]!.insert.replace('ci-dessous', 'ci-joint')
  const result = await publish(page, desired, 'content', '23/11/2026', async () => page, async (change) => {
    const [edit] = change.Contenus as Record<string, unknown>[]
    assert.deepEqual(edit!.Descriptif, typed(html.replace('ci-dessous', 'ci-joint'), 21))
    assert.equal(edit!.ListeDocumentsJoints, undefined)
    page = read(fixture([{ ...block, descriptif: edit!.Descriptif }], [homework]))
  })
  assert.equal(result.status, 'confirmed')
})

test('plusieurs retouches de texte restent localisées et les caractères HTML sont échappés', () => {
  const html = '<p style="color: blue">🤓 Voir la page 1.</p><div dir="ltr">Voir la page 1.</div>'
  const page = read(fixture([{ ...original, descriptif: typed(html, 21) }]))
  const desired = readSection(page).content
  desired[0]!.ops = plainDocument('🤓 Voir la page 2.\nLire la page 3 < 4 & 5 > 1.')
  const [edit] = sectionChange(page, 'content', desired).edits
  assert.deepEqual(edit!.Descriptif, typed('<p style="color: blue">🤓 Voir la page 2.</p><div dir="ltr">Lire la page 3 &lt; 4 &amp; 5 &gt; 1.</div>', 21))
})

test('les changements ambigus de styles, de liens et de paragraphes restent bloqués', () => {
  const html = '<p class="consigne">Voir <span style="color: red">ici</span> le <a href="https://exemple.fr">modèle</a>.</p>'
  const page = read(fixture([{ ...original, descriptif: typed(html, 21) }]))
  const [block] = readSection(page).content
  for (const ops of [
    plainDocument('Voir ici le document.'),
    plainDocument('Voir tout ici le modèle.'),
    plainDocument('Voir\nici le modèle.'),
    plainDocument('Télécharger le modèle.'),
    readFragment('<p><b>Voir</b> ici le modèle.</p>').ops
  ]) {
    assert.throws(() => sectionChange(page, 'content', [{ ...block!, ops }]), /mise en forme/)
  }
})

test('les exposants et indices du cahier se relisent et se publient avec les autres styles', () => {
  const html = '<p>H<sub>2</sub>O et <strong>x<sup>2</sup></strong></p>'
  const page = read(fixture([{ ...original, descriptif: typed(html, 21) }]))
  const blocks = readSection(page).content
  const { ops } = blocks[0]!
  assert.ok(validDocument(ops))
  assert.deepEqual(readFragment(documentHtml(ops)).ops, ops)
  assert.equal(documentText(ops), 'H2O et x2')
  assert.equal(validDocument([{ insert: '2\n', attributes: { script: 'inconnu' } }]), false)
  const power = ops.find(op => op.attributes?.script === 'super')!
  power.insert = '3'
  const saved = sectionChange(page, 'content', blocks).edits[0]!.Descriptif as { V: string }
  assert.deepEqual(readFragment(saved.V).ops, readFragment(html.replace('>2</sup>', '>3</sup>')).ops)
})

test('le compte professeur publie puis relit le contenu par le protocole du cahier', async () => {
  let journal = fixture([original], [homework])
  const calls: string[] = []
  const session = createSessionHandle(async (request) => {
    const wire = JSON.parse(String(request.content)), body = wire.dataSec.data
    assert.equal(wire.dataSec.Signature.onglet, 28)
    assert.equal(body.cours.N, course.id)
    assert.equal(body.numeroSemaine, 12)
    calls.push(wire.id)
    if (wire.id === 'SaisieCahierDeTextes') {
      assert.equal(body.forcerSaisie, false)
      assert.equal(body.ListeCahierDeTextes.length, 1)
      const change = body.ListeCahierDeTextes[0]
      assert.equal(change.N, 'journal')
      assert.deepEqual(change.DatePublication, date)
      assert.equal(change.Publie, true)
      assert.equal(change.commentairePrive, 'Note personnelle')
      assert.equal(change.ListeTravauxAFaire, undefined)
      const [edit] = change.Contenus
      assert.equal(edit.N, 'block')
      assert.equal(edit.E, 2)
      assert.equal(edit.L, original.L)
      assert.equal(edit.Categorie.N, 'tp')
      assert.equal(edit.ListeDocumentsJoints, undefined)
      assert.deepEqual(edit.Descriptif, typed('<div style="font-family: Arial, sans-serif; font-size: 13px"><div>Après &lt; &amp; &gt;</div></div>', 21))
      journal = fixture([{ ...original, descriptif: edit.Descriptif }], [homework])
    }
    else {
      assert.equal(wire.id, 'PageSaisieCahierDeTextes')
    }
    return {
      status: 200,
      headers: new Headers(),
      content: JSON.stringify({
        dataSec: {
          data: wire.id === 'PageSaisieCahierDeTextes' ? response(journal) : {}
        }
      })
    }
  })
  Object.assign(session, {
    information: {
      url: 'https://test.invalid/pronote',
      id: 123,
      order: 2,
      accountKind: 8,
      aesKey: 'a'.repeat(16),
      aesIV: 'b'.repeat(16),
      skipCompression: true,
      skipEncryption: true
    },
    instance: {
      version: [2026, 2, 8]
    }
  })
  const fetchPage = async () => deviceJournalPage(await teacherLessonJournal(session, course, 12), course.id)
  const page = (await fetchPage())!
  const outcome = await publish(page, edited(page), 'content', '25/11/2026', fetchPage,
    edit => saveTeacherLessonJournal(session, course, 12, edit))
  assert.equal(outcome.status, 'confirmed')
  assert.deepEqual(calls, ['PageSaisieCahierDeTextes', 'PageSaisieCahierDeTextes', 'SaisieCahierDeTextes', 'PageSaisieCahierDeTextes'])
})

test('un brouillon identique ou programmé devient visible aujourd’hui sans réécrire ses contenus', async () => {
  for (const scheduled of [undefined, typed('28/11/2026 0:0:0', 7)]) {
    let page = read(fixture([original], [], { datePublication: scheduled }))
    const field = draftSection(page)!
    assert.equal(field, 'content')
    const desired = readSection(page)[field]
    let writes = 0
    const saved = await publish(page, desired, field, '2026-11-23', async () => page, async (edit) => {
      writes++
      assert.equal(edit.Publie, true)
      assert.deepEqual(edit.DatePublication, date)
      assert.ok(!('Contenus' in edit) && !('ListeTravauxAFaire' in edit))
      page = read(fixture([original], [], { datePublication: edit.DatePublication }))
    })
    assert.equal(saved.status, 'confirmed')
    assert.equal(writes, 1)
    await assert.rejects(() => publish(page, desired, field, '2026-11-23', async () => page, async () => assert.fail()), /Aucune modification/)
  }
  assert.equal(draftSection(read(fixture([], [], { datePublication: undefined }))), undefined)
  assert.equal(draftSection(read(fixture([], [homework], { datePublication: undefined }))), 'homework')
  const later = read(fixture([original], [homework], { datePublication: typed('28/11/2026', 7) }))
  assert.ok(publishesOtherDrafts(later, 'content', '2026-11-23', 'immediate'))
  await assert.rejects(() => publish(later, readSection(later).content, 'content', '2026-11-23',
    async () => later, async () => assert.fail()), /confirmation/)
  const staysDraft = read(fixture([original], [], { datePublication: undefined }))
  const ignored = await publish(staysDraft, readSection(staysDraft).content, 'content', '2026-11-23', async () => staysDraft, async () => {})
  assert.equal(ignored.status, 'unconfirmed')
  const multiple = read(fixture([original, { ...original, N: 'b2' }], [], { datePublication: undefined }))
  await assert.rejects(() => publish(multiple, readSection(multiple).content.reverse(), 'content', '2026-11-23',
    async () => multiple, async () => assert.fail()), /rubrique diffèrent encore/)
})

test('sans dérogation le cahier suit PRONOTE et ne publie pas les devoirs en avance', async () => {
  const page = read(fixture([original], [homework], { datePublication: undefined }))
  assert.equal(publishesOtherDrafts(page, 'content', '2026-11-23'), false)
  assert.equal(publicationDate(page, '2026-11-23'), undefined)
  for (const forced of [false, true]) {
    let current = page
    const saved = await publishSection({
      page, field: 'content', desired: edited(page), today: '2026-11-23', whole: false,
      current: async () => true, read: async () => current, upload: async () => assert.fail(),
      save: async (change) => {
        assert.equal(change.Publie, false)
        assert.ok(!('DatePublication' in change))
        assert.ok(!('ListeTravauxAFaire' in change))
        const [block] = change.Contenus as Record<string, unknown>[]
        current = read(fixture([{ ...original, descriptif: block!.Descriptif }], [homework], { datePublication: forced ? date : undefined }))
      }
    })
    assert.equal(saved.status, forced ? 'unconfirmed' : 'confirmed')
  }
  for (const publishOn of [undefined, '2026-02-31']) {
    await assert.rejects(() => publishSection({
      page, field: 'content', desired: readSection(page).content, today: '2026-11-23', publishOn, whole: false,
      current: async () => true, read: async () => page, upload: async () => assert.fail(), save: async () => assert.fail()
    }), publishOn ? /Date de publication/ : /Aucune modification/)
  }
})

test('une date de visibilité choisie programme la publication ou déplace celle de PRONOTE', async () => {
  const later = typed('30/11/2026 0:0:0', 7)
  // A draft is written with the chosen date and confirmed by rereading it.
  let page = read(fixture([original], [], { datePublication: undefined }))
  const saved = await publishSection({
    page, field: 'content', desired: edited(page), today: '2026-11-23', publishOn: '2026-11-30', whole: false,
    current: async () => true, read: async () => page, upload: async () => assert.fail('aucun fichier à envoyer'),
    save: async (edit) => {
      assert.deepEqual(edit.DatePublication, later)
      const [block] = edit.Contenus as Record<string, unknown>[]
      page = read(fixture([{ ...original, descriptif: block!.Descriptif }], [], { datePublication: edit.DatePublication }))
    }
  })
  assert.equal(saved.status, 'confirmed')
  // Only an explicit override may advance a scheduled journal.
  assert.equal(publicationDate(page, '2026-11-23'), '2026-11-30')
  assert.equal(publicationDate(page, '2026-11-23', 'automatic'), undefined)
  assert.equal(publicationDate(page, '2026-11-23', 'immediate'), '2026-11-23')
  assert.equal(publicationDate(page, '2026-12-01', 'automatic'), '2026-11-30')
  assert.equal(publicationDate(page, '2026-12-01'), '2026-11-30')
  assert.equal(publicationDate(page, '2026-11-23', '2026-12-02'), '2026-12-02')
  // Reopening a confirmed future publication must not resend the same sections.
  await assert.rejects(() => publishSection({
    page, field: 'content', desired: readSection(page).content, today: '2026-11-23', publishOn: '2026-11-30', whole: false,
    current: async () => true, read: async () => page, upload: async () => assert.fail('aucun fichier à envoyer'),
    save: async () => assert.fail('la date est déjà enregistrée')
  }), /Aucune modification/)
  // A visible journal moves to the chosen date without rewriting its contents.
  const visible = read(fixture([original]))
  let writes = 0
  const moved = await publishSection({
    page: visible, field: 'content', desired: readSection(visible).content, today: '2026-11-25', publishOn: '2026-11-30', whole: false,
    current: async () => true, read: async () => writes ? read(fixture([original], [], { datePublication: later })) : visible,
    upload: async () => assert.fail('aucun fichier à envoyer'),
    save: async (edit) => {
      writes++
      assert.deepEqual(edit.DatePublication, later)
      assert.ok(!('Contenus' in edit))
    }
  })
  assert.equal(moved.status, 'confirmed')
  // Postponing never reveals the homework sooner; bringing a scheduled journal forward does.
  const scheduled = read(fixture([original], [homework], { datePublication: typed('28/11/2026', 7) }))
  assert.equal(publishesOtherDrafts(scheduled, 'content', '2026-11-23', '2026-11-30'), false)
  assert.ok(publishesOtherDrafts(scheduled, 'content', '2026-11-23', '2026-11-25'))
  assert.ok(publishesOtherDrafts(read(fixture([original], [homework], { datePublication: undefined })), 'content', '2026-11-23', '2026-11-30'))
  assert.equal(publishesOtherDrafts(read(fixture([original], [homework])), 'content', '2026-11-25', '2026-11-20'), false)
})

const firstSlot = { id: course.id, startDate: new Date(2026, 11, 16, 8, 20), endDate: new Date(2026, 11, 16, 9, 13), groupNames: ['5 1'] }
const firstPage = {
  listeCahiersDeTexte: typed([]), voirTousLeCDTetCharge: true, listeClasses: typed([{ L: '5 1' }]),
  DateCoursDeb: typed('16/12/2026 08:20:00', 7), DateCoursFin: typed('16/12/2026 09:13:00', 7),
  DateTravailAFaire: typed('18/12/2026', 7), ListeDocumentsJoints: typed([{ N: 'document', L: 'Fiche.pdf', G: 1 }])
}

test('un retrait du cahier attend une confirmation sur le bon créneau et conserve les vrais brouillons', () => {
  const source = {
    kind: 'lesson' as const, title: 'Mathématiques',
    sourceDescription: '<strong>Fractions :</strong><p>Comparer.</p>Fiche.pdf\n<strong>Pour le 18/12/2026 :</strong><p>Lire</p>'
  }
  const imported = { ...mergeLesson(undefined, source), fromFeed: true, schoolId: 'college' }
  assert.equal(needsJournalReview(imported), false)
  for (const sourceDescription of ['Classes : 5 1', '<strong>Donné le 15/12/2026 :</strong><p>À rendre aujourd’hui</p>']) {
    const empty = { ...source, sourceDescription }
    const gap = mergeLesson(imported, empty, true)
    assert.equal(gap.journalRefreshNeeded, true)
    assert.equal(needsJournalReview(gap), true)
    assert.deepEqual(mergeLesson(gap, empty, true), gap)
    assert.equal(gap.content, imported.content)
    assert.deepEqual(gap.attachments, imported.attachments)
    assert.equal(gap.homework, 'Lire')
    assert.equal(hasPriorJournal(gap), true)
    const check = (change = {}) => reviewJournalPage({ ...firstPage, ...change }, course.id, gap, firstSlot)
    assert.equal(reviewJournalPage(firstPage, course.id, gap), undefined)
    assert.equal(reviewJournalPage(firstPage, course.id, imported, firstSlot), undefined)
    assert.equal(reviewJournalPage(firstPage, course.id, { ...gap, journalAccess: 'locked' }, firstSlot), undefined)
    for (const change of [
      { voirTousLeCDTetCharge: false }, { listeCahiersDeTexte: undefined }, { verrouille: true },
      { listeClasses: typed([{ L: '6 3' }]) }, { DateCoursDeb: typed('16/12/2026 09:13:00', 7) }
    ]) {
      assert.equal(check(change), undefined)
    }
    const page = check()!
    assert.ok(page.initial)
    const remote = readSection(page)
    const contents = reconcileNativeParts(gap, 'content', remote.content)
    const cleared = reconcileNativeParts(contents.data, 'homework', remote.homework).data
    recordJournalRead(cleared, page)
    assert.equal(cleared.lessonTitle, '')
    assert.equal(cleared.content, '')
    assert.deepEqual(cleared.attachments, [])
    assert.equal(cleared.homework, '')
    assert.deepEqual(cleared.sourceSnapshot, empty)
    assert.equal(hasPriorJournal(cleared), false)
    assert.equal(needsJournalReview(mergeLesson(cleared, empty, true)), false)
    const draft = reconcileNativeParts({ ...gap, lessonTitle: 'Mon titre' }, 'content', remote.content)
    assert.equal(draft.state, 'conflict')
    assert.equal(draft.data.lessonTitle, 'Mon titre')
    assert.deepEqual(draft.data.attachments, imported.attachments)
  }
})

test('la première relecture complète les documents absents d’un ancien import sans référence', () => {
  const source = { kind: 'lesson' as const, title: 'Maths', start: '2026-11-09T08:00:00Z', sourceDescription: 'Classes : 4D' }
  const legacy = {
    ...source, sourceSnapshot: source, fromFeed: true, schoolId: 'college',
    lessonTitle: original.L, content: 'Avant', contentOps: plainDocument('Avant'), attachments: [],
    assignments: [{ text: 'Exercice 1', due: '2026-11-23' }, { text: 'Relire.', due: '23/11/2026' }],
    homework: 'Exercice 1\n\nRelire.', todos: [{ id: 'todo', text: 'Photocopier', done: false }]
  }
  const page = read(fixture([original], [
    { ...homework, ListePieceJointe: original.ListePieceJointe },
    { ...homework, N: 'ex2', descriptif: typed('<p>Relire.</p>', 21) }
  ]))
  const remote = readSection(page)
  const content = reconcileNativeParts(legacy, 'content', remote.content)
  assert.equal(content.state, 'pulled')
  assert.deepEqual(blocksOf(content.data), remote.content)
  assert.deepEqual(content.common, remote.content)
  const work = reconcileNativeParts(content.data, 'homework', remote.homework)
  assert.equal(work.state, 'pulled')
  assert.deepEqual(work.data.assignments, remote.homework)
  assert.deepEqual(work.common, remote.homework)
  assert.deepEqual(work.data.todos, legacy.todos)
  assert.deepEqual(sectionChange(page, 'content', blocksOf(work.data)).edits, [])
  assert.deepEqual(sectionChange(page, 'homework', work.data.assignments!).edits, [])

  for (const edit of [
    { lessonTitle: 'Mon titre' }, { content: 'Ma préparation' }, { contentOps: readFragment('<b>Avant</b>').ops },
    { attachments: [{ label: 'Lien', url: 'https://example.org/' }] }, { plannedCategory: 'Cours' },
    { categoryDrafts: { single: 'Cours' } }, { nativeJournalRead: true }, { fromFeed: false }
  ]) {
    assert.equal(reconcileNativeParts({ ...legacy, ...edit }, 'content', remote.content).state, 'conflict')
  }
  for (const edit of [{ text: 'Autre exercice' }, { due: '2026-11-24' }, { attachments: [{ label: 'Lien', url: 'https://example.org/' }] }]) {
    const assignments = [legacy.assignments[0]!, { ...legacy.assignments[1]!, ...edit }]
    const data = { ...legacy, assignments, homework: assignments.map(a => a.text).join('\n\n') }
    assert.equal(reconcileNativeParts(data, 'homework', remote.homework).state, 'conflict')
  }
  const repeated = { ...legacy, assignments: [legacy.assignments[0]!, legacy.assignments[0]!], homework: 'Exercice 1\n\nExercice 1' }
  const ambiguous = [remote.homework[0]!, { ...remote.homework[0]!, id: 'ex2', attachments: [] }]
  assert.equal(reconcileNativeParts(repeated, 'homework', ambiguous).state, 'conflict')
  const combined = { ...legacy, content: 'Avant\nCorrection\nSuite', contentOps: plainDocument('Avant\nCorrection\nSuite') }
  const next = { id: 'b2', title: 'Correction', ops: plainDocument('Suite'), attachments: [] }
  assert.equal(reconcileNativeParts(combined, 'content', [...remote.content, next]).state, 'conflict')
  // Once the document has been read, a local removal is an edit even with identical text.
  const removed = { ...content.data, nativeJournalRead: true, attachments: [] }
  const link = { base: legacy.content, native_base: JSON.stringify(remote.content) }
  assert.equal(reconcileNativeParts(removed, 'content', remote.content, link).state, 'write')
})

test('un ancien import sans référence est comparé au cahier vide sans être effacé', () => {
  const current = { kind: 'lesson' as const, title: 'Mathématiques', sourceDescription: 'Classes : 5 1' }
  const legacy = {
    ...current, sourceSnapshot: current, fromFeed: true, schoolId: 'college', lessonTitle: 'Angles',
    content: 'Tracer.', contentOps: plainDocument('Tracer.'), assignments: [], attachments: []
  }
  assert.equal(needsJournalReview(legacy), true)
  assert.equal(needsJournalReview({ ...legacy, sourceStatus: 'cancelled' }), false)
  assert.equal(needsJournalReview({ ...legacy, fromFeed: false }), false)
  assert.equal(needsJournalReview({ ...legacy, additionalContents: [] }), false)
  const page = reviewJournalPage(firstPage, course.id, legacy, firstSlot)!
  const observed = reconcileNativeParts(legacy, 'content', readSection(page).content)
  assert.equal(observed.state, 'write')
  assert.deepEqual(observed.common, [])
  assert.equal(observed.data.content, legacy.content)
  assert.equal(observed.data.lessonTitle, legacy.lessonTitle)
  recordJournalRead(observed.data, page)
  assert.equal(needsJournalReview(observed.data), false)
  assert.equal(hasPriorJournal(observed.data), false)
  assert.equal(hasPriorJournal({ ...observed.data, contentId: 'existant' }), true)
  recordJournalRead(observed.data, read(fixture([original])))
  assert.equal(observed.data.nativeJournalBlank, undefined)
  assert.equal(hasPriorJournal(observed.data), true)
})

test('après une lecture native, retirer le contenu ne retire pas le travail encore donné', () => {
  const source = { kind: 'lesson' as const, title: 'Maths', sourceDescription: '<strong>Pour le 18/12/2026 :</strong><p>Lire</p>' }
  const old = { ...source, sourceDescription: '<strong>Fractions :</strong><p>Avant</p>\n' + source.sourceDescription }
  const previous = readSection(read(fixture([original], [homework])))
  const saved = reconcileNativeParts({ kind: 'lesson', title: 'Maths' }, 'content', previous.content).data
  const data = { ...saved, sourceSnapshot: old, fromFeed: true, schoolId: 'college', nativeJournalRead: true }
  const changed = mergeLesson(data, source, true)
  assert.equal(needsJournalReview(changed), true)
  assert.equal(reviewJournalPage(firstPage, course.id, changed, firstSlot), undefined)
  const page = reviewJournalPage(response(fixture([], [homework])), course.id, changed)!
  const remote = readSection(page)
  assert.deepEqual(remote.homework, previous.homework)
  const base = { base: 'Avant', native_base: JSON.stringify(previous.content) }
  const pulled = reconcileNativeParts(changed, 'content', remote.content, base)
  assert.equal(pulled.state, 'pulled')
  assert.equal(pulled.data.contentId, undefined)
  assert.equal(pulled.data.content, '')
  const draft = reconcileNativeParts({ ...changed, lessonTitle: 'Mon titre' }, 'content', remote.content, base)
  assert.equal(draft.state, 'conflict')
  assert.equal(draft.data.lessonTitle, 'Mon titre')
})

test('première saisie sur un créneau identifié, avec contrôle du contenu et de la date après création', async () => {
  const before = deviceJournalPage(firstPage, course.id, false, firstSlot)!
  assert.ok(before.initial)
  assert.equal(before.nextDue, '18/12/2026')
  assert.equal(before.library?.length, 1)
  const desired = [{ title: 'Angles', ops: plainDocument('Tracer.'), attachments: [] }]
  let page = before
  const result = await publish(before, desired, 'content', '16/12/2026', async () => page, async (change) => {
    assert.equal(change.E, 1)
    assert.equal(change.N, -1)
    assert.deepEqual(change.DatePublication, typed('16/12/2026 0:0:0', 7))
    const [block] = change.Contenus as Record<string, unknown>[]
    assert.equal(block!.E, 1)
    page = read(fixture([{ N: 'nouveau', L: block!.L, descriptif: block!.Descriptif }], [], {
      datePublication: change.DatePublication, commentairePrive: '', listeElementsProgrammeCDT: typed([])
    }))
  })
  assert.equal(result.status, 'confirmed')
  const concurrent = await publish(before, desired, 'content', '16/12/2026', async () => page, async () => assert.fail('un autre cahier est apparu'))
  assert.equal(concurrent.status, 'changed')
  const absent = await publish(before, desired, 'content', '16/12/2026', async () => before, async () => {})
  assert.equal(absent.status, 'unconfirmed')
})

test('un nouveau cahier est créé sans forcer une date de visibilité', async () => {
  let page = deviceJournalPage(firstPage, course.id, false, firstSlot)!
  const desired = [{ title: 'Angles', ops: plainDocument('Tracer.'), attachments: [] }]
  const result = await publishSection({
    page, field: 'content', desired, today: '2026-12-16', whole: false,
    current: async () => true, read: async () => page, upload: async () => assert.fail(),
    save: async (change) => {
      assert.equal(change.E, 1)
      assert.equal(change.Publie, false)
      assert.ok(!('DatePublication' in change))
      const [block] = change.Contenus as Record<string, unknown>[]
      page = read(fixture([{ N: 'nouveau', L: block!.L, descriptif: block!.Descriptif }], [], {
        datePublication: undefined, commentairePrive: ''
      }))
    }
  })
  assert.equal(result.status, 'confirmed')
})

test('la première saisie accepte la fin de la récréation du même créneau sans déplacer le cours', () => {
  const lesson = {
    id: course.id, groupNames: ['6 3'], blockPosition: 84, blockLength: 4,
    startDate: new Date(2026, 11, 16, 9, 13), endDate: new Date(2026, 11, 16, 10, 6)
  }
  const endings = ['08h35', '08h50', '09h05', '09h13', '09h28', '09h43', '09h58', '10h06', '10h41']
  const grid = { blocksPerDay: 40, endings, attendanceEndings: endings.with(7, '10h26') }
  const slot = journalSlot(lesson, grid)
  const page = {
    ...firstPage, listeClasses: typed([{ L: '6 3' }]),
    DateCoursDeb: typed('16/12/2026 09:13:00', 7), DateCoursFin: typed('16/12/2026 10:26:00', 7)
  }
  const decode = (change = {}, target = slot) => deviceJournalPage({ ...page, ...change }, course.id, false, target)
  assert.ok(decode()?.initial)
  assert.ok(decode({ DateCoursFin: typed('16/12/2026 10:06:00', 7) })?.initial)
  assert.equal(lesson.endDate.getTime(), new Date(2026, 11, 16, 10, 6).getTime())
  for (const change of [
    { DateCoursFin: typed('16/12/2026 10:16:00', 7) }, { DateCoursFin: typed('17/12/2026 10:26:00', 7) },
    { DateCoursDeb: typed('16/12/2026 09:12:00', 7) }, { listeClasses: typed([{ L: '5 1' }]) }, { verrouille: true }
  ]) {
    assert.equal(decode(change), undefined)
  }
  for (const change of [
    { attendanceEndings: undefined }, { attendanceEndings: endings.with(7, '10h66') },
    { endings: endings.with(7, '10h05') }, { blocksPerDay: 41 }
  ]) {
    assert.equal(decode({}, journalSlot(lesson, { ...grid, ...change })), undefined)
  }
})

test('un premier devoir sans contenu reprend la prochaine échéance du créneau', async () => {
  const before = deviceJournalPage(firstPage, course.id, false, firstSlot)!
  let page = before
  const result = await publish(before, [{ text: 'Lire le chapitre' }], 'homework', '16/12/2026', async () => page, async (change) => {
    assert.equal(change.E, 1)
    assert.equal(change.Contenus, undefined)
    const [work] = change.ListeTravauxAFaire as Record<string, unknown>[]
    assert.deepEqual(work!.Date, typed('18/12/2026 0:0:0', 7))
    page = read(fixture([], [{ ...homework, descriptif: work!.Descriptif, PourLe: work!.Date }], {
      datePublication: change.DatePublication, commentairePrive: undefined
    }))
  })
  assert.equal(result.status, 'confirmed')
})

test('une liste vide ne suffit pas pour autoriser la première saisie', () => {
  assert.equal(deviceJournalPage(firstPage, course.id), undefined)
  assert.equal(deviceJournalPage(firstPage, 'autre', false, firstSlot), undefined)
  for (const change of [
    { DateCoursDeb: undefined }, { DateCoursFin: typed('16/12/2026 09:15:00') }, { listeClasses: typed([{ L: '5 2' }]) },
    { listeClasses: typed([{ L: '5 1' }, { L: '5 2' }]) }, { verrouille: true }, { listeCahiersDeTexte: undefined },
    { listeCahiersDeTexte: typed([{ ...fixture([]), cours: typed({ N: 'autre' }) }]) },
    { listeCahiersDeTexte: typed([{ ...fixture([]), verrouille: true }]) }
  ]) {
    assert.equal(deviceJournalPage({ ...firstPage, ...change }, course.id, false, firstSlot), undefined)
  }
  const draft = { kind: 'lesson', title: 'Mathématiques', content: 'Brouillon' } as const
  assert.equal(hasPriorJournal(draft), false)
  assert.equal(hasPriorJournal({ ...draft, journalAccess: 'locked' }), true)
  assert.equal(hasPriorJournal({ ...draft, nativeJournalRead: true }), true)
  assert.equal(hasPriorJournal({ ...draft, contentId: 'existant' }), true)
  assert.equal(hasPriorJournal({ ...draft, sourceSnapshot: { sourceDescription: '<strong>Fractions</strong><p>Comparer.</p>' } }), true)
})

test('un créneau verrouillé ou ambigu, les contenus multiples et les devoirs ciblés restent protégés', () => {
  const j = fixture([original], [homework])
  assert.equal(read({ ...j, verrouille: true }), undefined)
  assert.equal(deviceJournalPage({ listeCahiersDeTexte: typed([]), voirTousLeCDTetCharge: true }, course.id), undefined)
  assert.equal(deviceJournalPage(response(j), 'other'), undefined)
  assert.equal(deviceJournalPage({ listeCahiersDeTexte: typed([j, j]) }, course.id), undefined)
  assert.equal(read(fixture([original, original])), undefined)
  const p = read(fixture([original, { ...original, N: 'b2' }]))
  assert.deepEqual(sectionChange(p, 'content', readSection(p).content).edits, [])
  const rich = read(fixture([{ ...original, descriptif: typed('<b>Important</b>') }]))
  assert.equal(sectionChange(rich, 'content', edited(rich)).edits.length, 1)
  const targeted = read(fixture([], [{ ...homework, estPourTous: false }]))
  assert.throws(() => sectionChange(targeted, 'homework', []))
  assert.ok(publishesOtherDrafts(read(fixture([original], [homework], { datePublication: undefined })), 'content', '2026-11-23', 'immediate'))
  const work = readSection(read(j)).homework
  assert.deepEqual(sectionChange(read(j), 'homework', [{ ...work[0]!, due: '30/11/2026' }]).edits[0]!.Date, typed('30/11/2026 0:0:0', 7))
})

test('une modification concurrente et une réponse positive sans enregistrement ne valident jamais un envoi', async () => {
  const before = read(fixture([original]))
  const missing = await publish(before, edited(before), 'content', '30/11/2026', async () => undefined,
    async () => assert.fail('aucune publication sans retrouver le cahier du créneau'))
  assert.equal(missing.status, 'changed')
  const changed = read(fixture([{ ...original, descriptif: typed('Autre version', 21) }]))
  const refused = await publish(before, edited(before), 'content', '23/11/2026', async () => changed,
    async () => assert.fail('aucune écriture attendue'))
  assert.equal(refused.status, 'changed')
  let writes = 0
  const unconfirmed = await publish(before, edited(before), 'content', '23/11/2026', async () => before, async () => writes++)
  assert.equal(unconfirmed.status, 'unconfirmed')
  assert.equal(writes, 1)
  let page = before
  const lostDocument = await publish(page, edited(page), 'content', '23/11/2026', async () => page, async (edit) => {
    const [block] = edit.Contenus as Record<string, unknown>[]
    page = read(fixture([{ ...original, descriptif: block!.Descriptif, ListePieceJointe: typed([]) }]))
  })
  assert.equal(lostDocument.status, 'unconfirmed')
})

test('l’ajout d’un devoir reprend l’échéance de PRONOTE et la relecture confirme le texte et la date', async () => {
  const before = read(fixture([], []))
  const local = [{ text: 'Lire le chapitre' }]
  for (const correctDate of [false, true]) {
    let current = before
    const result = await publish(before, local, 'homework', '23/11/2026', async () => current, async (edit) => {
      const [work] = edit.ListeTravauxAFaire as Record<string, unknown>[]
      assert.equal(work!.E, 1)
      assert.equal(work!.estPourTous, true)
      assert.deepEqual(work!.Date, date)
      current = read(fixture([], [{ ...homework, descriptif: work!.Descriptif, PourLe: correctDate ? date : typed('24/11/2026', 7) }]))
    })
    assert.equal(result.status, correctDate ? 'confirmed' : 'unconfirmed')
  }
})

test('les catégories viennent du compte et le changement ciblé conserve le brouillon et ses documents', async () => {
  const catalog = { ListeCategories: typed([{ N: 'tp', L: 'TP' }, { N: 'ds', L: 'Devoir sur table' }]) }
  const session = createSessionHandle(async (request) => {
    const wire = JSON.parse(String(request.content))
    assert.equal(wire.id, 'PageSaisieCahierDeTextes_General')
    assert.equal(wire.dataSec.Signature.onglet, 28)
    assert.equal(wire.dataSec.data.DemandeDomainePresence, false)
    return {
      status: 200,
      headers: new Headers(),
      content: JSON.stringify({
        dataSec: {
          data: catalog
        }
      })
    }
  })
  Object.assign(session, {
    information: {
      url: 'https://test.invalid/pronote',
      id: 123,
      order: 2,
      accountKind: 8,
      aesKey: 'a'.repeat(16),
      aesIV: 'b'.repeat(16),
      skipCompression: true,
      skipEncryption: true
    },
    instance: {
      version: [2026, 2, 8]
    }
  })
  const options = schoolCategories(await teacherJournalCategories(session))
  assert.deepEqual([...options.keys()], ['TP', 'Devoir sur table'])
  assert.equal(schoolCategories({ ListeCategories: typed([{ N: 'a', L: 'TP' }, { N: 'b', L: 'TP' }]) }).size, 0)
  const rich = { ...original, N: 'block2', descriptif: typed('<b>Deuxième contenu</b>', 21) }
  const journal = (selected: typeof rich) => read(fixture([original, selected], [homework], { datePublication: undefined }))
  const before = journal(rich), ds = options.get('Devoir sur table')!
  let current = before
  const confirmed = await changeDeviceCategory(before, 1, ds, async () => current, async (change) => {
    assert.equal(change.Publie, false)
    assert.equal(change.DatePublication, undefined)
    assert.equal(change.ListeTravauxAFaire, undefined)
    const [edit] = change.Contenus as Record<string, unknown>[]
    assert.equal(edit!.N, 'block2')
    assert.equal(edit!.E, 2)
    assert.deepEqual(edit!.Descriptif, rich.descriptif)
    assert.equal(edit!.ListeDocumentsJoints, undefined)
    assert.deepEqual(edit!.Categorie, ds)
    current = journal({ ...rich, categorie: typed({ N: 'ds', L: 'Devoir sur table' }) })
  })
  assert.equal(confirmed, current)
  assert.equal(await changeDeviceCategory(before, 1, ds, async () => current, async () => assert.fail('aucune écriture')), undefined)
  assert.equal(await changeDeviceCategory(before, 1, ds, async () => before, async () => {}), undefined)
})

test('un type choisi avant la première lecture est rattaché au contenu identifié', () => {
  const local = { kind: 'lesson' as const, title: 'Mathématiques', lessonTitle: 'Calcul', content: 'Lire.', plannedCategory: 'Cours' }
  const block = { title: 'Calcul', ops: plainDocument('Lire.'), attachments: [], id: 'block' }
  const observed = reconcileNativeParts(local, 'content', [block])
  assert.equal(observed.state, 'equal')
  assert.equal(observed.data.contentId, 'block')
  assert.equal(observed.data.plannedCategory, undefined)
  assert.deepEqual(observed.data.categoryDrafts, { [lessonCategoryKey('block')]: 'Cours' })
  const empty = reconcileNativeParts(local, 'content', [])
  assert.equal(empty.state, 'write')
  assert.equal(empty.data.plannedCategory, 'Cours')
})

test('des références renouvelées rejoignent les blocs identiques et préservent les types en préparation', () => {
  const first = { id: 'ancien', title: 'Cours', ops: plainDocument('Lire.'), attachments: [] }
  const last = { ...first, id: 'stable', ops: plainDocument('Tracer.') }
  const remote = [{ ...first, id: 'nouveau' }, last]
  const previous = lessonCategoryKey(first.id), next = lessonCategoryKey(remote[0]!.id)
  const data = {
    kind: 'lesson' as const, title: 'Mathématiques', start: '2026-12-01T13:06:00Z', contentId: first.id, lessonTitle: first.title, content: 'Lire.',
    lessonCategories: [{ key: previous, title: 'Cours', name: 'Cours' }], categoryDrafts: { [previous]: 'TP' },
    additionalContents: [last]
  }
  const link = { native_base: JSON.stringify([{ ...first, ops: plainDocument('Avant') }, last]), base: '' }
  const result = reconcileNativeParts(data, 'content', remote, link)
  assert.equal(result.state, 'equal')
  assert.equal(result.data.contentId, 'nouveau')
  assert.deepEqual(result.common, remote)
  assert.deepEqual(result.data.categoryDrafts, { [next]: 'TP' })
  assert.deepEqual(result.data.lessonCategories, [{ key: next, title: 'Cours', name: 'Cours' }])
  assert.deepEqual(data.categoryDrafts, { [previous]: 'TP' })

  const conflict = (blocks: JournalBlock[], item = data) => assert.equal(reconcileNativeParts(item, 'content', blocks, link).state, 'conflict')
  conflict([{ ...remote[0]!, ops: readFragment('<b>Lire.</b>').ops }, last])
  conflict([{ ...remote[0]!, attachments: [{ label: 'Fiche', providerName: 'Fiche' }] }, last])
  conflict([last, remote[0]!])
  conflict([{ ...first, id: 'nouveau' }, { ...first, id: 'autre' }], { ...data, additionalContents: [{ ...first, id: 'stable' }] })
  conflict(remote, { ...data, categoryDrafts: { [previous]: 'TP', [next]: 'Devoir' } })
})

test('un nouvel identifiant PRONOTE préserve le brouillon, même après « garder ma version »', async () => {
  const before = { ...original, N: 'initial', ListePieceJointe: typed([]) }
  const visible = (id: string) => read(fixture([{ ...before, N: id }], [homework], { datePublication: undefined }))
  const data = {
    kind: 'lesson' as const, title: 'Mathématiques', start: '2026-12-18T07:20:00Z',
    contentId: before.N, lessonTitle: 'Jeu', content: 'Consigne modifiée',
    attachments: [{ label: 'Lien', url: 'https://example.org/jeu' }],
    categoryDrafts: { [lessonCategoryKey(before.N)]: 'Cours' }
  }
  const page = visible('actuel')
  const remote = readSection(page).content
  for (const previous of ['initial', 'intermédiaire', 'actuel']) {
    const link = { base: 'Avant', native_base: JSON.stringify(readSection(visible(previous)).content) }
    const result = reconcileNativeParts(data, 'content', remote, link)
    assert.equal(result.state, 'write')
    assert.deepEqual(result.common, remote)
    assert.equal(result.data.contentId, 'actuel')
    assert.equal(result.data.content, data.content)
    assert.deepEqual(result.data.categoryDrafts, { [lessonCategoryKey('actuel')]: 'Cours' })
    assert.deepEqual(result.data.attachments, data.attachments)
    const saved = reconcileNativeParts(result.data, 'content', remote, { ...link, native_base: JSON.stringify(result.common) })
    assert.equal(saved.state, 'write')
    const plan = sectionChange(page, 'content', blocksOf(saved.data))
    assert.equal(plan.edits.length, 1)
    assert.equal(plan.edits[0]?.N, 'actuel')
    assert.equal(plan.edits[0]?.E, 2)
    assert.equal(plan.documents[0]?.url, data.attachments[0]!.url)
    let current = page
    const publication = await publishSection({
      page, field: 'content', desired: blocksOf(saved.data), today: '2026-12-16', whole: false,
      current: async () => true, read: async () => current, upload: async () => assert.fail(),
      save: async (change, files) => {
        const [block] = change.Contenus as Record<string, unknown>[]
        assert.equal(change.Publie, false)
        const content = { ...before, N: block!.N, L: block!.L, descriptif: block!.Descriptif, ListePieceJointe: typed(files) }
        current = read(fixture([content], [homework], { datePublication: undefined }))
      }
    })
    assert.equal(publication.status, 'confirmed')
    const after = reconcileNativeParts(saved.data, 'content', readSection(current).content, link, { alreadyPublished: true, adoptPublication: true })
    assert.equal(after.state, 'equal')
    for (const changed of [{ title: 'Autre' }, { ops: plainDocument('Autre texte') }, { attachments: data.attachments }]) {
      const observed = reconcileNativeParts(data, 'content', [{ ...remote[0]!, ...changed }], link)
      assert.equal(observed.state, 'conflict')
    }
  }
  const task = { id: 'initial', text: 'Lire.', due: '2026-12-19' }
  const link = { base: 'Lire.', native_base: JSON.stringify([task]) }
  const edited = { ...data, assignments: [{ ...task, text: 'Relire.' }] }
  const renewed = reconcileNativeParts(edited, 'homework', [{ ...task, id: 'nouveau' }], link)
  assert.equal(renewed.state, 'write')
  assert.equal(renewed.data.assignments?.[0]?.id, 'nouveau')
  assert.equal(reconcileNativeParts(edited, 'homework', [{ ...task, id: 'nouveau', due: '2026-12-21' }], link).state, 'conflict')
})

test('un identifiant de bibliothèque renouvelé ne crée pas de conflit lors d’une correction ou d’un changement de type', () => {
  const file = { N: 'ancienne', G: 1, L: 'Construction.pdf' }
  const current = { ...file, N: 'actuelle' }
  const html = '<p><strong>Activité :</strong> Voir le modèle ci-dessous.</p>'
  const open = (id: string, document: typeof file) => deviceJournalPage({
    ...response(fixture([{ ...original, N: id, descriptif: typed(html, 21), ListePieceJointe: typed([document]) }])),
    ListeDocumentsJoints: typed([document])
  }, course.id)!
  const before = readSection(open('bloc', file)).content
  const link = { base: documentText(before[0]!.ops), native_base: JSON.stringify(before) }
  const data = {
    kind: 'lesson' as const, title: 'Mathématiques', start: '2026-12-15T13:06:00Z',
    contentId: 'bloc', lessonTitle: original.L, content: link.base, contentOps: before[0]!.ops, attachments: before[0]!.attachments,
    categoryDrafts: { [lessonCategoryKey('bloc')]: 'Cours' }
  }
  const corrected = readFragment(html.replace('ci-dessous', 'ci-joint')).ops
  const draft = { ...data, content: documentText(corrected), contentOps: corrected }
  for (const id of ['bloc', 'renouvelé']) {
    const page = open(id, current)
    const remote = readSection(page).content
    const typeOnly = reconcileNativeParts(data, 'content', remote, link, { library: page.library })
    assert.equal(typeOnly.state, 'equal')
    assert.deepEqual(typeOnly.data.categoryDrafts, { [lessonCategoryKey(id)]: 'Cours' })
    assert.equal(typeOnly.data.attachments?.[0]?.libraryId, current.N)
    assert.deepEqual(sectionChange(page, 'content', typeOnly.common).edits, [])

    const result = reconcileNativeParts(draft, 'content', remote, link, { library: page.library })
    assert.equal(result.state, 'write')
    assert.equal(result.data.contentId, id)
    assert.equal(result.data.attachments?.[0]?.libraryId, current.N)
    assert.equal(result.data.content, draft.content)
    assert.deepEqual(result.common, remote)
    const desired = blocksOf(result.data)
    assert.deepEqual(journalDifferences('content', desired, remote).map(row => row.label), ['Texte'])
    const plan = sectionChange(page, 'content', desired)
    assert.deepEqual(readFragment((plan.edits[0]!.Descriptif as { V: string }).V).ops, corrected)
    assert.equal(plan.edits[0]?.ListeDocumentsJoints, undefined)
    assert.deepEqual(plan.uploads, [])
    assert.equal(data.attachments[0]?.libraryId, file.N)
  }
  const remote = readSection(open('bloc', current)).content
  for (const library of [undefined, [file, current], [current, { ...file, N: 'homonyme' }]]) {
    const result = reconcileNativeParts(draft, 'content', remote, link, { library })
    assert.equal(result.state, 'conflict')
    assert.equal(result.data.attachments?.[0]?.libraryId, file.N)
  }
  const replacement = [{ ...data.attachments[0]!, libraryId: 'choix-explicite' }]
  const result = reconcileNativeParts({ ...data, attachments: replacement }, 'content', remote, link, { library: [current] })
  assert.equal(result.state, 'conflict')
  assert.deepEqual(result.data.attachments, replacement)
})

test('une nouvelle référence de pièce jointe du devoir ne masque pas un vrai changement de consigne', () => {
  const file = { label: 'Consigne.pdf', providerName: 'Consigne.pdf', libraryId: 'ancien' }
  const task = { id: 'ex', text: 'Lire.', due: '2026-12-18', attachments: [file] }
  const link = { base: task.text, native_base: JSON.stringify([task]) }
  const data = { kind: 'lesson' as const, title: 'Mathématiques', assignments: [{ ...task, text: 'Terminer.' }] }
  const remote = { ...task, attachments: [{ ...file, libraryId: 'nouveau' }] }
  const options = { library: [{ N: 'nouveau', G: 1, L: file.label }] }
  const draft = reconcileNativeParts(data, 'homework', [remote], link, options)
  assert.equal(draft.state, 'write')
  assert.equal(draft.data.assignments?.[0]?.text, 'Terminer.')
  assert.deepEqual(draft.data.assignments?.[0]?.attachments, remote.attachments)
  const changed = { ...remote, text: 'Corriger.' }
  const conflict = reconcileNativeParts(data, 'homework', [changed], link, options)
  assert.equal(conflict.state, 'conflict')
  assert.deepEqual(journalDifferences('homework', conflict.data.assignments!, [changed]).map(row => row.label), ['Consigne'])
})

test('une nouvelle référence de devoir exige la même consigne, la même échéance et les mêmes documents', () => {
  const prior = { id: 'ancien', text: 'Lire', due: '2026-12-10', attachments: [{ label: 'Fiche', url: 'https://exemple.fr/a' }] }
  const data = { kind: 'lesson' as const, title: 'Français', start: '2026-12-01T13:06:00Z', assignments: [prior] }
  const link = { native_base: JSON.stringify([{ ...prior, text: 'Avant' }]), base: '' }
  const remote = { ...prior, id: 'nouveau', due: '10/12/2026' }
  const result = reconcileNativeParts(data, 'homework', [remote], link)
  assert.equal(result.state, 'equal')
  assert.deepEqual(result.data.assignments, [{ ...prior, id: remote.id }])
  for (const change of [{ due: '11/12/2026' }, { text: 'Écrire' }, { attachments: [{ label: 'Fiche', url: 'https://exemple.fr/b' }] }]) {
    assert.equal(reconcileNativeParts(data, 'homework', [{ ...remote, ...change }], link).state, 'conflict')
  }
})

test('plusieurs blocs, titres, liens, fichiers et échéances se comparent avec leurs identités', () => {
  const page = read(fixture([original, { ...original, N: 'b2' }], [homework]))
  const desired = readSection(page).content
  desired.splice(0, 1)
  desired[0]!.title = 'Titre modifié'
  desired[0]!.ops = [{
    insert: 'Nouvelle séance',
    attributes: {
      bold: true
    }
  }, { insert: '\n' }]
  desired[0]!.attachments = [{ label: 'Cours.pdf', fileId: '1'.repeat(64) }, { label: 'Page', url: 'https://example.org/' }]
  const plan = sectionChange(page, 'content', desired)
  assert.deepEqual(plan.edits.map(r => [r.N, r.E]), [['b2', 2], ['block', 3]])
  assert.equal(plan.uploads.length, 1)
  assert.equal(plan.documents.length, 2)
  assert.equal(publicationMatches('content', desired, page, page), false)
  const work = [{ ...readSection(page).homework[0]!, due: '02/12/2026' }, { text: 'Un deuxième devoir', due: '04/12/2026' }]
  const tasks = sectionChange(page, 'homework', work)
  assert.deepEqual(tasks.edits.map(t => t.E), [2, 1])
  assert.equal(sectionChange(page, 'homework', []).edits[0]!.E, 3)
})

test('un envoi multipart conserve les octets et la session professeur', async () => {
  const { uploadTeacherFile } = await import('../server/pronote/pawnote.ts')
  const session = createSessionHandle()
  Object.assign(session, {
    information: {
      url: 'https://test.invalid/pronote',
      id: 123,
      order: 2,
      accountKind: 8,
      aesKey: 'a'.repeat(16),
      aesIV: 'b'.repeat(16),
      skipCompression: true,
      skipEncryption: true
    },
    instance: {
      version: [2026, 2, 8]
    }
  })
  const bytes = Uint8Array.of(255, 0, 13, 10, 128)
  const id = await uploadTeacherFile(session, 'https://test.invalid/pronote/professeur.html', 'annexe.pdf', bytes, async (url, init) => {
    assert.equal(String(url), 'https://test.invalid/pronote/uploadfilesession/8/123')
    assert.equal(init?.redirect, 'manual')
    const form = init!.body as FormData
    assert.equal(form.get('u_idR'), 'SaisieCahierDeTextes')
    assert.deepEqual(new Uint8Array(await (form.get('files[]') as Blob).arrayBuffer()), bytes)
    return Response.json({ etat: 1 })
  })
  assert.ok(id)
  assert.equal(session.information.order, 4)
})

test('sans iCal, une fiche reçoit les blocs natifs puis conserve un brouillon et détecte les changements concurrents', () => {
  const remote = readSection(read(fixture([original, { ...original, N: 'b2', L: 'Suite' }], [homework])))
  const empty = { kind: 'lesson' as const, title: 'Mathématiques' }
  const first = reconcileNativeParts(empty, 'content', remote.content)
  assert.equal(first.state, 'pulled')
  assert.equal(first.data.additionalContents?.[0]?.id, 'b2')
  const link = { native_base: JSON.stringify(first.common), base: '' }
  assert.equal(reconcileNativeParts(first.data, 'content', remote.content, link).state, 'equal')
  const local = { ...first.data, lessonTitle: 'Mon brouillon' }
  assert.equal(reconcileNativeParts(local, 'content', remote.content, link).state, 'write')
  const changed = remote.content.map(b => ({ ...b, title: 'Titre distant' }))
  const conflict = reconcileNativeParts(local, 'content', changed, link)
  assert.equal(conflict.state, 'conflict')
  assert.equal(conflict.data.lessonTitle, 'Mon brouillon')
  assert.equal(reconcileNativeParts(local, 'content', changed, link, { alreadyPublished: true }).data.lessonTitle, 'Mon brouillon')
  assert.equal(reconcileNativeParts(local, 'content', changed, link, { alreadyPublished: true, adoptPublication: true }).data.lessonTitle, 'Titre distant')
  const work = reconcileNativeParts(empty, 'homework', remote.homework)
  const moved = { ...work.data, assignments: [{ ...work.data.assignments![0]!, due: '2026-12-01' }] }
  assert.equal(reconcileNativeParts(moved, 'homework', remote.homework, { native_base: JSON.stringify(work.common), base: '' }).state, 'write')
})

test('un titre conserve les liens intégrés et un document de même nom doit conserver son identité', () => {
  const block = { ...original, descriptif: typed('<p>Lire <a href="https://example.org/cours">le cours</a>.</p>', 21) }
  const page = read(fixture([block]))
  const desired = readSection(page).content
  desired[0]!.title = 'À lire'
  assert.ok(desired[0]!.attachments.some(a => a.url === 'https://example.org/cours'))
  const plan = sectionChange(page, 'content', desired)
  assert.deepEqual(plan.edits[0]?.Descriptif, block.descriptif)
  assert.equal(plan.edits[0]?.ListeDocumentsJoints, undefined)
  const saved = { ...block, L: 'À lire' }
  assert.equal(publicationMatches('content', desired, read(fixture([saved])), page), true)
  assert.equal(publicationMatches('content', desired, read(fixture([{ ...saved, ListePieceJointe: typed([{ N: 'différent', G: 1, L: 'Fiche.pdf' }]) }])), page), false)
})

test('un nouveau contenu est créé avec son propre type et vérifié par relecture', async () => {
  const page = read(fixture([original]))
  const desired = [...readSection(page).content, {
    title: 'Atelier', ops: plainDocument('Construire.'), attachments: [], plannedCategory: 'Travaux pratiques'
  }]
  const category = { N: 'pratique', G: 0 }
  const categories = new Map([['Travaux pratiques', category]])
  assert.throws(() => sectionChange(page, 'content', desired, new Map()), /pas proposé/)
  const reread = (label: string) => read(fixture([original, { N: 'second', L: 'Atelier',
    descriptif: typed(documentHtml(desired[1]!.ops), 21), categorie: typed({ ...category, L: label }) }]))
  assert.equal(publicationMatches('content', desired, reread('Cours'), page), false)
  let saved = false
  const result = await publishSection({
    page, field: 'content', desired, categories, today: '2026-12-01', whole: false, current: async () => true,
    read: async () => saved ? reread('Travaux pratiques') : page,
    upload: async () => assert.fail('aucun fichier'),
    save: async (change) => {
      const blocks = change.Contenus as Record<string, unknown>[]
      assert.equal(blocks.length, 1)
      assert.deepEqual(blocks[0]!.Categorie, category)
      saved = true
    }
  })
  assert.equal(result.status, 'confirmed')
})

test('une copie sans catégorie conserve la référence non attribuée de PRONOTE', () => {
  const page = read(fixture([]))
  const blocks = [{ plannedCategory: 'Aucune', title: 'Angles', ops: plainDocument('Tracer.'), attachments: [] }]
  const edit = sectionChange(page, 'content', blocks, new Map()).edits[0]!
  assert.deepEqual(edit.Categorie, { N: 0 })
  const saved = read(fixture([{ N: 'copie', L: 'Angles', descriptif: edit.Descriptif, categorie: typed({ N: 0 }) }]))
  assert.ok(publicationMatches('content', blocks, saved, page))
})

test('la bibliothèque rattache le fichier choisi sans nouvel upload, même avec deux noms identiques', async () => {
  const other = { N: 'other', G: 1, L: 'Fiche.pdf' }
  const link = { N: 'link', G: 0, L: 'Simulation', url: 'https://example.org/simulation' }
  const library = typed([{ N: 'document', G: 1, L: 'Fiche.pdf' }, other, link])
  const open = (file: unknown) => deviceJournalPage({
    ...response(fixture([{ ...original, ListePieceJointe: typed([file]) }], [homework])),
    ListeDocumentsJoints: library
  }, course.id)!
  const page = open({ N: 'document', G: 1, L: 'Fiche.pdf' })
  const block = readSection(page).content[0]!
  assert.equal(block.attachments[0]!.libraryId, 'document')
  const legacy = { label: 'Fiche.pdf', providerName: 'Fiche.pdf' }
  const source = { kind: 'lesson' as const, schoolId: 'college', attachments: [legacy] }
  assert.deepEqual(eventContent(source, block.attachments).blocks[0]?.attachments, block.attachments)
  assert.equal(eventContent(source, [...block.attachments, { ...legacy, libraryId: 'other' }]).omitted, true)
  const desired = [{ ...block, attachments: [{ label: 'Fiche.pdf', providerName: 'Fiche.pdf', libraryId: 'other' }] }]
  const changes = sectionChange(page, 'content', desired)
  assert.deepEqual(changes.uploads, [])
  assert.deepEqual(changes.documents, [])
  assert.deepEqual(changes.edits[0]!.ListeDocumentsJoints, [
    { N: 'other', E: 1, G: 1, L: 'Fiche.pdf', estUnLienInterne: false },
    { N: 'document', G: 1, E: 3 }
  ])
  assert.equal(publicationMatches('content', desired, page, page), false)
  assert.equal(publicationMatches('content', desired, open(other), page), true)
  assert.equal(journalDifferences('content', desired, [block])[0]?.label, 'Document 1 · Bibliothèque PRONOTE')
  let saved = false
  const actions = {
    page, field: 'content' as const, desired, today: '2026-12-01', whole: false, current: async () => true,
    read: async () => saved ? open(other) : page,
    upload: async () => assert.fail('Le document existe déjà dans la bibliothèque.'),
    save: async (change: Record<string, unknown>, files: unknown[]) => {
      assert.deepEqual(change.Contenus, changes.edits)
      assert.deepEqual(files, [])
      saved = true
    }
  }
  const gone = await publishSection({ ...actions, read: async () => ({ ...page, library: [] }) })
  assert.equal(gone.status, 'changed')
  assert.equal(saved, false)
  assert.equal((await publishSection(actions)).status, 'confirmed')
  assert.throws(() => sectionChange(page, 'content', [{ ...block, attachments: [{ ...desired[0]!.attachments[0]!, libraryId: 'another-school' }] }]), /bibliothèque/)
  const work = [{ ...readSection(page).homework[0]!, attachments: [{ label: 'Simulation', url: link.url, libraryId: 'link' }] }]
  const workPlan = sectionChange(page, 'homework', work)
  assert.deepEqual(workPlan.edits[0]!.ListeDocumentsJoints, [{ N: 'link', E: 1, G: 0, L: 'Simulation', url: link.url, estUnLienInterne: false }])
  assert.deepEqual(workPlan.documents, [])
})

test('un devoir composé de deux documents garde les deux associations lors de la publication et de la copie', () => {
  const files = ['Figures.pdf', 'Consigne.pdf'].map((L, i) => ({ N: 'pdf-' + i, L, G: 1 }))
  const attachments = libraryResources(files).map(row => row.attachment)
  const before = { ...read(fixture([original])), library: files }
  const desired = [{ text: '', due: '2026-11-23', attachments }]
  const plan = sectionChange(before, 'homework', desired)
  assert.deepEqual(plan.documents, [])
  assert.deepEqual(plan.edits[0]!.Descriptif, typed('', 21))
  assert.deepEqual((plan.edits[0]!.ListeDocumentsJoints as { N: string }[]).map(row => row.N), attachments.map(file => file.libraryId))
  const reread = (rows: typeof files) => ({
    ...read(fixture([original], [{ ...homework, descriptif: undefined, ListePieceJointe: typed(rows) }])), library: files
  })
  assert.equal(publicationMatches('homework', desired, reread(files), before), true)
  assert.equal(publicationMatches('homework', desired, reread(files.slice(1)), before), false)
  assert.deepEqual(eventContent({ kind: 'lesson', schoolId: 'college', assignments: desired }).assignments[0]?.attachments, attachments)
})

test('le catalogue écarte les références ambiguës et conserve les fichiers dont la date est inconnue', () => {
  const pdf = { G: 1, L: 'Fiche.pdf' }
  const input = [
    { ...pdf, N: 'ok', Date: typed('15/10/2026') },
    { ...pdf, N: 'absent', Date: typed('31/02/2026') },
    { ...pdf, N: 'doublon' }, { ...pdf, N: 'doublon' },
    { G: 0, N: 'invalide', L: 'Lien', url: 'javascript:texte' }
  ]
  assert.deepEqual(libraryResources(input).map(r => [r.attachment.libraryId, r.date]), [['ok', '2026-10-15'], ['absent', undefined]])
})

test('la copie d’une séance conserve le gras sans marge de paragraphe et laisse le devoir au style de la grille PRONOTE', () => {
  const lesson = { kind: 'lesson' as const, title: 'Mathématiques', schoolId: 'college' }
  const contentOps = readFragment('<b>Escape game :</b> Voyage à Cendlard.').ops
  const text = 'Faire l’activité bilan sur les fractions.'
  const copy = eventContent({
    ...lesson, content: documentText(contentOps), contentOps,
    assignments: [{ id: 'ancien', text, due: '2027-01-05' }]
  })
  const before = read(fixture([]))
  for (const replace of [false, true]) {
    const pasted = pastedEntry(lesson, copy, replace)
    const [block] = sectionChange(before, 'content', blocksOf(pasted)).edits
    assert.deepEqual(block!.Descriptif, typed('<div style="font-family: Arial, sans-serif; font-size: 13px">'
      + '<div><strong>Escape game :</strong> Voyage à Cendlard.</div></div>', 21))
    const [work] = sectionChange(before, 'homework', pasted.assignments!).edits
    assert.deepEqual(work!.Descriptif, typed(text, 21))
    assert.equal(work!.avecMiseEnForme, false)
  }
})

test('les consignes restent du texte littéral avec leurs lignes vides et les devoirs déjà mis en forme sont préservés', () => {
  const before = read(fixture([], [homework]))
  const desired = [{ ...readSection(before).homework[0]!, text: 'Si x < 3 & y > 1\n\nÉcrire <b>.' }]
  const [edit] = sectionChange(before, 'homework', desired).edits
  assert.deepEqual(edit!.Descriptif, typed('Si x &lt; 3 &amp; y &gt; 1<br><br>Écrire &lt;b&gt;.', 21))
  const after = read(fixture([], [{ ...homework, descriptif: edit!.Descriptif }]))
  assert.equal(publicationMatches('homework', desired, after, before), true)

  const rich = { ...homework, descriptif: typed('<b>Lire</b> la leçon.', 21), avecMiseEnForme: true }
  const page = read(fixture([], [rich]))
  const [moved] = sectionChange(page, 'homework', [{ ...readSection(page).homework[0]!, due: '24/11/2026' }]).edits
  assert.deepEqual(moved!.Descriptif, rich.descriptif)
  assert.equal(moved!.avecMiseEnForme, true)
  assert.throws(() => sectionChange(page, 'homework', desired), /mise en forme/)
})

test('les nouveaux contenus utilisent Arial 13 px sans modifier les styles personnalisés des anciens', () => {
  const before = read(fixture([], []))
  const { ops } = readFragment('<h2 align="center">Consignes</h2><div><br></div><ul><li><b>Tracer</b></li><li>Mesurer</li></ul>')
  const content = [{ title: 'Activité', ops, attachments: [] }]
  const [block] = sectionChange(before, 'content', content).edits
  const html = (block!.Descriptif as { V: string }).V
  assert.ok(html.includes('<h2 style="margin: 0; text-align: center">Consignes</h2><div><br></div><ul style="margin: 0">'))
  assert.deepEqual(readFragment(html).ops, ops)

  const page = read(fixture([{ ...original, descriptif: block!.Descriptif }]))
  const styled = readSection(page).content
  styled[0]!.ops = readFragment('<p><em>Corriger</em></p>').ops
  const [edit] = sectionChange(page, 'content', styled).edits
  assert.deepEqual(edit!.Descriptif, typed('<div style="font-family: Arial, sans-serif; font-size: 13px"><div><em>Corriger</em></div></div>', 21))

  const previous = '<p style="font-family: Georgia; font-size: 17px">Tracer.</p>'
  const custom = read(fixture([{ ...original, descriptif: typed(previous, 21) }]))
  const correction = readSection(custom).content
  correction[0]!.ops = plainDocument('Mesurer.')
  assert.deepEqual(sectionChange(custom, 'content', correction).edits[0]!.Descriptif, typed(previous.replace('Tracer', 'Mesurer'), 21))
})

test('la publication conserve les couleurs et permet de modifier uniquement la mise en forme', () => {
  const html = '<p><span style="color: rgb(35, 92, 173)">Mesurer</span></p>'
  const page = read(fixture([{ ...original, descriptif: typed(html, 21) }]))
  const blocks = readSection(page).content
  assert.deepEqual(blocks[0]!.ops[0]!.attributes, { color: '#235cad' })
  assert.deepEqual(sectionChange(page, 'content', blocks).edits, [])
  blocks[0]!.ops = readFragment('<p style="text-align: center"><span style="background-color: #ffe985">Mesurer</span></p>').ops
  const saved = sectionChange(page, 'content', blocks).edits[0]!.Descriptif as { V: string }
  assert.equal(saved.V, '<div style="font-family: Arial, sans-serif; font-size: 13px"><div style="text-align: center"><span style="background-color: #ffe985">Mesurer</span></div></div>')
  const reloaded = read(fixture([{ ...original, descriptif: typed(saved.V, 21) }]))
  assert.deepEqual(sectionChange(reloaded, 'content', blocks).edits, [])
})
