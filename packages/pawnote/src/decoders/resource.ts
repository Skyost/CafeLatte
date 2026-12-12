import type { SessionHandle, Resource } from "../models/index.ts";
import { decodeResourceContent } from "./resource-content.ts";
import { decodePronoteDate } from "./pronote-date.ts";
import { decodeSubject } from "./subject.ts";

/**
 * Decode a resource from the server response.
 * @param resource - The resource data from the server.
 * @param session - The current session handle.
 * @returns The decoded resource object.
 */
export const decodeResource = (resource: any, session: SessionHandle): Resource => {
  return {
    id: resource.N,
    startDate: decodePronoteDate(resource.Date.V),
    endDate: decodePronoteDate(resource.DateFin.V),
    subject: decodeSubject(resource.Matiere.V),

    haveAssignment: typeof resource.dateTAF !== "undefined",
    assignmentDeadline: resource.dateTAF?.V && decodePronoteDate(resource.dateTAF.V),

    teachers: resource.listeProfesseurs.V.map((teacher: any) => teacher.L),
    groups: resource.listeGroupes.V.map((group: any) => group.L),

    backgroundColor: resource.CouleurFond,
    contents: resource.listeContenus.V.map((content: any) => decodeResourceContent(content, session))
  };
};
