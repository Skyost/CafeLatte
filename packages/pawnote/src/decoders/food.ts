import type { Food } from "../models/index.ts";
import { decodeFoodAllergen } from "./food-allergen.ts";
import { decodeFoodLabel } from "./food-label.ts";

/**
 * Decode a food from the server response.
 * @param food - The food data from the server.
 * @returns The decoded food object.
 */
export const decodeFood = (food: any): Food => {
  return {
    name: food.L,
    allergens: food.listeAllergenesAlimentaire.V.map(decodeFoodAllergen),
    labels: food.listeLabelsAlimentaires.V.map(decodeFoodLabel)
  };
};
