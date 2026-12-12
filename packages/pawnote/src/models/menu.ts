import type { Meal } from "./meal.ts";

export type Menu = Readonly<{
  date: Date
  lunch?: Meal
  dinner?: Meal
}>;
