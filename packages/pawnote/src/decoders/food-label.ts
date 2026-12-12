import type { FoodLabel } from "../models/index.ts";

export const decodeFoodLabel = (label: any): FoodLabel => ({
  name: label.L,
  color: label.couleur
});

