import type { WeekMenu } from "../models/index.ts";
import { decodeFoodAllergen } from "./food-allergen.ts";
import { decodeFoodLabel } from "./food-label.ts";
import { decodeDomain } from "./domain.ts";
import { decodeMenu } from "./menu.ts";

export const decodeWeekMenu = (menu: any): WeekMenu => ({
  containsLunch: menu.AvecRepasMidi,
  containsDinner: menu.AvecRepasSoir,

  days: menu.ListeJours.V.map(decodeMenu),
  weeks: decodeDomain(menu.DomaineDePresence.V),

  allergens: menu.ListeAllergenes.V.map(decodeFoodAllergen),
  labels: menu.Listelabels.V.map(decodeFoodLabel)
});
