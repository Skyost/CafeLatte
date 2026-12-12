import type { NotebookAbsence } from "./notebook-absence.ts";
import type { NotebookDelay } from "./notebook-delay.ts";
import type { NotebookObservation } from "./notebook-observation.ts";
import type { NotebookPrecautionaryMeasure } from "./notebook-precautionary-measure.ts";
import type { NotebookPunishment } from "./notebook-punishment.ts";

export type Notebook = Readonly<{
  absences: NotebookAbsence[];
  delays: NotebookDelay[]
  punishments: NotebookPunishment[]
  observations: NotebookObservation[]
  precautionaryMeasures: NotebookPrecautionaryMeasure[]
}>;
