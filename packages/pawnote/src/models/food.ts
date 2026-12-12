import type { FoodAllergen } from "./food-allergen.ts";
import type { FoodLabel } from "./food-label.ts";

export type Food = Readonly<{
  name: string
  allergens: ReadonlyArray<FoodAllergen>
  labels: ReadonlyArray<FoodLabel>
}>;
