import type { InstanceParameters, TimetableClassLesson } from "../models/index.ts";
import { list, row, unwrap, type Row } from "./rows.ts";

function dateText(value: unknown) {
  const date = unwrap(value);
  const parts = typeof date === "string" && /^(\d{1,2})\/(\d{1,2})\/(\d{4})(?:\s|$)/.exec(date);
  return parts ? parts[1]!.padStart(2, "0") + "/" + parts[2]!.padStart(2, "0") + "/" + parts[3] : undefined;
}

function blockHtml(block: Row) {
  const html = unwrap(block.descriptif);
  if (block.descriptif == null && list(block.ListePieceJointe)?.length) {
    return "";
  }
  if (typeof html !== "string") {
    return;
  }
  return html;
}

/** A timetable occurrence eligible for a first entry, after checking the school's timetable flags. */
export type JournalSlot = Pick<TimetableClassLesson, "id" | "startDate" | "endDate" | "groupNames"> & {
  /** End of the same block including the break, when confirmed by the school's attendance grid. */
  attendanceEndDate?: Date
};

function gridTime(day: Date, label?: string) {
  const time = label?.match(/^([01]?\d|2[0-3])h([0-5]\d)$/);
  if (!time) {
    return;
  }
  const date = new Date(day);
  date.setHours(Number(time[1]), Number(time[2]), 0, 0);
  return date;
}

/**
 * The journal can include the following break in DateCoursFin. Pair the two school
 * grids by the lesson's last block, keeping the actual timetable end for the agenda.
 */
export function journalSlot(
  course: Pick<TimetableClassLesson, "id" | "startDate" | "endDate" | "groupNames" | "blockPosition" | "blockLength">,
  grid: Pick<InstanceParameters, "blocksPerDay" | "endings" | "attendanceEndings">
): JournalSlot {
  const last = course.blockPosition % grid.blocksPerDay + course.blockLength - 1;
  if (!grid.attendanceEndings || course.blockLength < 1 || last < 0 || last >= grid.blocksPerDay) {
    return course;
  }
  const end = gridTime(course.startDate, grid.endings[last]);
  const attendanceEndDate = gridTime(course.startDate, grid.attendanceEndings[last]);
  return end?.getTime() === course.endDate.getTime() && attendanceEndDate && attendanceEndDate > end
    ? { ...course, attendanceEndDate }
    : course;
}

/** PRONOTE encodes school wall times in the SDK's local timezone. */
export function journalDateTime(d: Date) {
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${pad(d.getDate())}/${pad(d.getMonth() + 1)}/${d.getFullYear()} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
}

/** Read the native catalogue, distinguishing an unavailable catalogue from an empty one. */
export function libraryRows(page: unknown): Row[] | undefined {
  const list = (page as { ListeDocumentsJoints?: { V?: unknown } } | undefined)?.ListeDocumentsJoints?.V;
  return Array.isArray(list) ? list.filter((r): r is Row => !!r && typeof r === "object" && !Array.isArray(r)) : undefined;
}

/**
 * Before the first save, the teacher page identifies the lesson by its times and class
 * but returns no journal row. An empty list alone cannot identify a writable occurrence.
 */
export function isBlankJournal(data: unknown, slot: JournalSlot) {
  const page = row(data);
  const groups = list(page?.listeClasses);
  const end = unwrap(page?.DateCoursFin);
  return list(page?.listeCahiersDeTexte)?.length === 0 && page?.verrouille !== true
    && unwrap(page?.DateCoursDeb) === journalDateTime(slot.startDate)
    && (end === journalDateTime(slot.endDate) || (!!slot.attendanceEndDate && end === journalDateTime(slot.attendanceEndDate)))
    && slot.groupNames.length === 1 && !!slot.groupNames[0] && groups?.length === 1 && groups[0]?.L === slot.groupNames[0];
}

/** Decode one journal. Only an independently verified slot can supply a first-entry page. */
export function decodeTeacherJournal(data: unknown, course: string, includeLocked = false, slot?: JournalSlot) {
  const page = row(data);
  const candidates = list(page?.listeCahiersDeTexte)?.filter((j) => row(unwrap(j.cours))?.N === course);
  const initial = slot?.id === course && isBlankJournal(data, slot);
  const journal: Row | undefined = initial
    ? { cours: { V: { N: course } }, verrouille: false, listeContenus: { V: [] }, ListeTravailAFaire: { V: [] } }
    : candidates?.length === 1 ? candidates[0] : undefined;
  if (!journal || (journal.verrouille !== false && !(includeLocked && journal.verrouille === true))) {
    return;
  }
  if (journal.N != null && typeof journal.N !== "string" && journal.N !== 0) {
    return;
  }
  // The native editor supplies empty lists when either optional property is absent.
  const contents = journal.listeContenus === undefined ? [] : list(journal.listeContenus);
  const allWork = journal.ListeTravailAFaire === undefined ? [] : list(journal.ListeTravailAFaire);
  if (!contents || !allWork || contents.some((c) => typeof c.N !== "string" || !c.N)
    || allWork.some((w) => typeof w.N !== "string" || !w.N)) {
    return;
  }
  // A page may also show homework assigned during another lesson and due in this one.
  if (allWork.some((w) => !row(unwrap(w.cours))?.N)) {
    return;
  }
  const work = allWork.filter((w) => row(unwrap(w.cours))?.N === course);
  if ([contents, work].some((blocks) => new Set(blocks.map((b) => b.N)).size !== blocks.length)) {
    return;
  }
  const descriptions = work.map(blockHtml);
  const assignments = descriptions.every((t) => typeof t === "string")
    ? work.map((w, i) => ({ html: descriptions[i]!, due: dateText(w.PourLe) }))
    : undefined;
  const library = libraryRows(data);
  return {
    journal,
    initial,
    ...(library && { library }),
    contents,
    work,
    assignments,
    publication: dateText(journal.datePublication),
    nextDue: dateText(page?.DateTravailAFaire)
  };
}

/** A decoded, identified journal page suitable for subsequent reads or edits. */
export type TeacherJournalPage = NonNullable<ReturnType<typeof decodeTeacherJournal>>;

/** Return the native choices for the school, before applying label or storage limits. */
export function teacherCategoryRows(response: unknown) {
  return list(row(response)?.ListeCategories);
}

function entity(v: unknown) {
  const item = row(unwrap(v));
  return item?.N != null ? { N: item.N, ...(item.G != null && { G: item.G }) } : undefined;
}
function themes(block?: Row) {
  return list(block?.ListeThemes)?.map((t) => ({ N: t.N, ...(t.G != null && { G: t.G }) })) || [];
}

/** A category edit leaves the rich description, the other blocks and the publication schedule intact. */
export async function changeTeacherCategory<T extends Omit<TeacherJournalPage, "assignments">>(page: T, index: number, category: Row,
  read: () => Promise<T | undefined>, save: (edit: Row) => Promise<unknown>) {
  const fresh = await read(), block = page.contents[index];
  if (!fresh || JSON.stringify(page.journal) !== JSON.stringify(fresh.journal) || !block
    || !page.journal.N || typeof unwrap(block.descriptif) !== "string" || (unwrap(page.journal.datePublication) && !page.publication)) {
    return;
  }
  await save({
    N: page.journal.N,
    E: 2,
    Publie: !!page.publication,
    DatePublication: page.journal.datePublication,
    commentairePrive: page.journal.commentairePrive,
    noteProchaineSeance: page.journal.noteProchaineSeance,
    Contenus: [{ N: block.N, E: 2, L: block.L ?? "", Categorie: category, Descriptif: block.descriptif,
      parcoursEducatif: block.parcoursEducatif ?? -1, ListeThemes: themes(block),
      ...(block.objectifs != null && { objectifs: block.objectifs }) }]
  });
  const after = await read();
  if (!after || after.journal.N !== page.journal.N || after.publication !== page.publication
    || after.contents.length !== page.contents.length || after.work.length !== page.work.length
    || unwrap(after.journal.datePublication) !== unwrap(page.journal.datePublication)
    || !page.work.every((task) => after.work.some((w) => w.N === task.N && unwrap(w.descriptif) === unwrap(task.descriptif)
      && dateText(w.PourLe) === dateText(task.PourLe)))) {
    return;
  }
  const intact = page.contents.every((before, i) => {
    const confirmed = after.contents.find((c) => c.N === before.N);
    const files = (b: Row) => list(b.ListePieceJointe)?.map((f) => f.N) || [];
    return confirmed && confirmed.L === before.L && unwrap(confirmed.descriptif) === unwrap(before.descriptif)
      && JSON.stringify(files(confirmed)) === JSON.stringify(files(before))
      && entity(confirmed.categorie)?.N === (i === index ? category.N : entity(before.categorie)?.N);
  });
  return intact ? after : undefined;
}
