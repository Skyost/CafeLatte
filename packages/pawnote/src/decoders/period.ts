import type { Period } from "../models/index.ts";
import { decodePronoteDate } from "./pronote-date.ts";

export const decodePeriod = (period: any): Period => {
  return {
    id: period.N,
    kind: period.G,
    name: period.L,

    startDate: decodePronoteDate(period.dateDebut.V),
    endDate: decodePronoteDate(period.dateFin.V)
  };
};
