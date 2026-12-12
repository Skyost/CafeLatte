import type { NotebookObservation, Subject } from "../models/index.ts";
import { decodePronoteDate } from "./pronote-date.ts";
import { decodeSubject } from "./subject.ts";

export const decodeNotebookObservation = (observation: any): NotebookObservation => {
  let subject: Subject | undefined;

  if ("L" in observation.matiere.V && observation.matiere.V.N !== "0") {
    subject = decodeSubject(observation.matiere.V);
  }

  return {
    id: observation.N,
    date: decodePronoteDate(observation.date.V),

    opened: observation.estLue,
    shouldParentsJustify: observation.avecARObservation,

    name: observation.L,
    kind: observation.genreObservation,
    sectionID: observation.rubrique.V.N,

    subject,
    reason: observation.commentaire
  };
};
