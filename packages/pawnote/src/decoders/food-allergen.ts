import type { FoodAllergen } from "../models/index.ts";

export const decodeFoodAllergen = (allergen: any): FoodAllergen => ({
  name: allergen.L,
  color: allergen.couleur
});
