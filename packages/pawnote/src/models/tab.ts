import type { Period } from "./period.ts";
import type { TabLocation } from "./tab-location.ts";

export type Tab = Readonly<{
  defaultPeriod?: Period
  location: TabLocation
  periods: Period[]
}>;
