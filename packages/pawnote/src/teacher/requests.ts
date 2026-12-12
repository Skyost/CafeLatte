import { RateLimitedError, SuspendedIPError, TabLocation, type SessionHandle, type TimetableClassLesson } from "../models/index.ts";
import { RequestFN } from "../core/request-function.ts";
import { apiProperties } from "../api/private/api-properties.ts";
import { propertyCaseInsensitive } from "../api/private/property-case-insensitive.ts";
import { requestTimetable } from "../api/timetable.ts";
import { timetableICalURL } from "../api/helpers/ical.ts";
import { decodeAttachment } from "../decoders/attachment.ts";
import { decodeTimetable } from "../decoders/timetable.ts";
import { planningCourses, planningJournal, planningResources, type PlanningClass, RecentReads } from "./planning.ts";
import { isBlankJournal, libraryRows, type JournalSlot } from "./journal.ts";
import { list, row, unwrap } from "./rows.ts";

type Course = Pick<TimetableClassLesson, "id" | "kind">;

async function requestEnvelope(session: SessionHandle, name: string, tab: TabLocation, data?: Record<string, unknown>): Promise<Record<string, unknown>> {
  const fields = apiProperties(session);
  const request = new RequestFN(session, name, {
    [fields.signature]: {
      onglet: tab
    },
    ...(data && { [fields.data]: data })
  });
  return (await request.send()).data;
}

async function requestPage(session: SessionHandle, name: string, tab: TabLocation, data?: Record<string, unknown>) {
  const response = await requestEnvelope(session, name, tab, data);
  return response[apiProperties(session).data];
}

/** Collect the journal availability and planning resources before decoding the timetable. */
async function fetchTimetable(session: SessionHandle, week: number) {
  const data = await requestTimetable(session, propertyCaseInsensitive("numeroSemaine", week)) as {
    ListeCours?: {
      N: string
      utilisable?: boolean
      utilisableCDT?: boolean
      AvecCdT?: boolean
      cahierDeTextes?: unknown
      estAnnule?: boolean
      ListeContenus?: {
        V: {
          N?: string
          G?: number
          L?: string
        }[]
      }
    }[]
  };
  const classes = new Map<string, PlanningClass>();
  const blankSlots = new Set<string>();
  for (const course of data.ListeCours || []) {
    // PRONOTE omits the usability flags for ordinary, unrestricted lessons.
    if (!course.estAnnule && course.utilisable !== false && course.utilisableCDT !== false && !course.AvecCdT && !course.cahierDeTextes) {
      blankSlots.add(course.N);
    }
    const labels = course.ListeContenus?.V;
    if (labels && !labels.some((e) => e.G === 2)) {
      const whole = labels.filter((e) => e.G === 1);
      if (whole.length === 1 && whole[0]?.N && whole[0].L) {
        classes.set(course.N, { N: whole[0].N, L: whole[0].L, G: 1 });
      }
    }
  }
  return { ...decodeTimetable(data, session), planningClasses: classes, blankSlots };
}

const timetables = new WeakMap<SessionHandle, RecentReads<Awaited<ReturnType<typeof fetchTimetable>>>>();
const planning = new WeakMap<SessionHandle, RecentReads<ReturnType<typeof planningCourses> | null>>();
const services = new WeakMap<SessionHandle, RecentReads<ReturnType<typeof planningResources> | null>>();
const deniedPlanning = new WeakSet<SessionHandle>();

/** Only ordinary editor reads reuse a timetable. Publication and explicit imports always refresh it. */
export async function teacherTimetableFromWeek(session: SessionHandle, week: number, reuse = false) {
  let cache = timetables.get(session);
  if (!cache) {
    timetables.set(session, cache = new RecentReads());
  }
  const key = String(week);
  const cached = reuse && cache.get(key);
  if (cached) {
    return cached;
  }
  if (!reuse) {
    planning.delete(session);
  }
  return cache.put(key, await fetchTimetable(session, week));
}

/** Errors raised before PRONOTE answers, or that ask every request to wait, concern the whole session. */
function sessionWide(error: unknown) {
  return error instanceof RateLimitedError || error instanceof SuspendedIPError
    || (!!error && typeof error === "object" && "statusCode" in error);
}

/**
 * Read the class and subject's week only when this session advertises teacher planning access.
 * `cached` tells the caller that another lesson's read supplied the week, so it may predate a later observation.
 */
export async function teacherPlanningJournal(session: SessionHandle, group: PlanningClass | undefined, course: TimetableClassLesson, week: number) {
  const tab = TabLocation.TeacherPlanning;
  if (!group || course.groupNames.length !== 1 || course.groupNames[0] !== group.L || !course.subject || deniedPlanning.has(session)
    || !session.user.authorizations.tabs.some((location) => Number(location) === tab)) {
    return;
  }
  let cache = planning.get(session);
  if (!cache) {
    planning.set(session, cache = new RecentReads());
  }
  try {
    const subjectKey = JSON.stringify([group.N, course.subject.id, course.subject.name, week]);
    let response = cache.get(subjectKey);
    const cached = response !== undefined;
    if (!cached) {
      let subjects = services.get(session);
      if (!subjects) {
        services.set(session, subjects = new RecentReads());
      }
      const selection = JSON.stringify([group.N, course.subject.id, course.subject.name]);
      let resources = subjects.get(selection);
      if (resources === undefined) {
        const response = await requestPage(session, "ListeMatieresPublicsCDTPlanning", tab, { ressource: group });
        resources = subjects.put(selection, planningResources(response, course.subject) ?? null);
      }
      response = resources
        ? planningCourses(await requestPage(session, "CDTPlanning", tab, {
          ressource: group,
          listeRessources: resources,
          domaine: { _T: 8, V: "[" + week + "]" },
          avecCategories: false
        }))
        : null;
      cache.put(subjectKey, response ?? null);
    }
    const journal = planningJournal(response ?? undefined, course, week);
    return journal && { journal, cached };
  }
  catch (error) {
    if (sessionWide(error)) {
      throw error;
    }
    // The request format was never confirmed by every server. Any refusal leaves the detailed read in charge.
    deniedPlanning.add(session);
    planning.delete(session);
  }
}

/** Request the teacher's private iCalendar export URL using the active provider session. */
export async function teacherCalendarURL(session: SessionHandle) {
  if ((session.instance.version[0] ?? 0) < 2024) {
    return null;
  }
  const account = await requestPage(session, "PageInfosPerso", TabLocation.Account);
  const entry = list(row(row(account)?.iCal)?.liste)?.[0];
  if (typeof entry?.paramICal !== "string" || typeof entry.paramSuppl !== "string" || !entry.paramICal || !entry.paramSuppl) {
    return null;
  }
  const feed = new URL(timetableICalURL(session, entry.paramICal, "mesinformations"));
  feed.searchParams.set("param", entry.paramSuppl);
  return feed;
}

const journalTab = TabLocation.TeacherJournal;

/** Request the school-defined categories available for lesson content. */
export function teacherJournalCategories(session: SessionHandle) {
  return requestPage(session, "PageSaisieCahierDeTextes_General", journalTab, {
    DemandeDomainePresence: false
  });
}

/** Read the native journal for the selected course and school week. */
export function teacherLessonJournal(session: SessionHandle, course: Course, week: number) {
  return requestPage(session, "PageSaisieCahierDeTextes", journalTab, {
    cours: {
      N: course.id,
      G: course.kind
    },
    numeroSemaine: week,
    avecCDT: true,
    avecJoursPresence: false
  });
}

/** Submit the journal change and associated file operations for one course. */
export function saveTeacherLessonJournal(
  session: SessionHandle,
  course: Pick<Course, "id">,
  week: number,
  journal: Record<string, unknown>,
  files?: Record<string, unknown>[]
) {
  return requestPage(session, "SaisieCahierDeTextes", journalTab, {
    cours: {
      N: course.id
    },
    numeroSemaine: week,
    ListeCahierDeTextes: [journal],
    ...(files?.length && { ListeFichiers: files }),
    forcerSaisie: false
  });
}

/** Submit only the single global resource edit. No lesson or publication state is sent. */
export async function saveTeacherLibraryResource(session: SessionHandle, course: Pick<Course, "id">, week: number, change: Record<string, unknown>, confirmed: boolean) {
  const response = await requestEnvelope(session, "SaisieCahierDeTextes", journalTab, {
    ...(confirmed ? {} : { cours: { N: course.id }, numeroSemaine: week }),
    ListeFichiers: [change],
    forcerSaisie: confirmed
  });
  return response.RapportSaisie;
}

/** The journals of a page that belong to the given course. */
function courseJournals(page: unknown, course: string) {
  return list(row(page)?.listeCahiersDeTexte)?.filter((journal) => row(unwrap(journal.cours))?.N === course);
}

/** Read the attachments of the selected course and week. */
export async function teacherLessonAttachments(session: SessionHandle, course: Course, week: number) {
  const matches = courseJournals(await teacherLessonJournal(session, course, week), course.id);
  const journal = matches?.length === 1 ? matches[0] : undefined;
  const work = list(journal?.ListeTravailAFaire)?.filter((block) => row(unwrap(block.cours))?.N === course.id) ?? [];
  const blocks = [...(list(journal?.listeContenus) ?? []), ...work];
  return blocks.flatMap((block) => (list(block.ListePieceJointe) ?? []).map((file) => decodeAttachment(file, session)));
}

/**
 * Read the raw document library, only when the page designates this lesson.
 * The caller decides which entries it accepts, then decodes them with `decodeAttachment`.
 */
export async function teacherLibraryRows(session: SessionHandle, course: Course, week: number, slot?: JournalSlot) {
  const page = await teacherLessonJournal(session, course, week);
  if (courseJournals(page, course.id)?.length === 1 || (slot?.id === course.id && isBlankJournal(page, slot))) {
    return libraryRows(page);
  }
}

/** Send the teacher's binary document as a Blob without a lossy text conversion. */
export function uploadTeacherFile(
  session: SessionHandle,
  portal: string,
  name: string,
  bytes: Uint8Array<ArrayBuffer>,
  send = fetch
) {
  return session.queue.push(async () => {
    const info = session.information;
    const url = new URL(info.url + "/uploadfilesession/" + info.accountKind + "/" + info.id);
    if (url.origin !== new URL(portal).origin || url.protocol !== "https:") {
      throw Error("Serveur de fichiers PRONOTE inattendu.");
    }
    const fields = apiProperties(session);
    const call = new RequestFN(session, "SaisieCahierDeTextes", {});
    const id = "selecfile_" + crypto.randomUUID();
    const form = new FormData();
    form.append(fields.fileUploadOrderNumber, call.process().order);
    form.append(fields.fileUploadSession, String(info.id));
    form.append(fields.fileUploadRequestId, "SaisieCahierDeTextes");
    form.append(fields.fileUploadFileId, id);
    form.append("files[]", new Blob([bytes]), name);
    const result = await send(url, {
      method: "POST",
      body: form,
      redirect: "manual",
      signal: AbortSignal.timeout(30000)
    });
    if (!result.ok || ((await result.json()) as { etat?: number }).etat !== 1) {
      throw Error("PRONOTE n’a pas accepté le document.");
    }
    info.order++;
    return id;
  });
}
