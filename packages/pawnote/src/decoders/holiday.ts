import type { Holiday } from "../models/index.ts";
import { decodePronoteDate } from "./pronote-date.ts";

export const decodeHoliday = (holiday: any): Holiday => {
  return {
    id: holiday.N,
    name: holiday.L,
    startDate: decodePronoteDate(holiday.dateDebut.V),
    endDate: decodePronoteDate(holiday.dateFin.V)
  };
};
