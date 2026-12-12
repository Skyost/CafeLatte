import type { Holiday } from "./holiday.ts";
import type { Period } from "./period.ts";
import type { WeekFrequency } from "./week-frequency.ts";

export type InstanceParameters = Readonly<{
  nextBusinessDay: Date
  firstMonday: Date
  firstDate: Date
  lastDate: Date

  /**
   * Allows to recognize the device for next authentications.
   */
  navigatorIdentifier: string
  version: number[]
  endings: string[]
  /** The attendance grid may include the break following a lesson. */
  attendanceEndings?: string[]
  periods: Period[]
  holidays: Holiday[]
  weekFrequencies: Map<number, WeekFrequency>
  blocksPerDay: number
}>;
