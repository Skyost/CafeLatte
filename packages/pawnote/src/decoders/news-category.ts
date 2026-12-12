import type { NewsCategory } from "../models/index.ts";

export const decodeNewsCategory = (category: any): NewsCategory => {
  return {
    id: category.N,
    name: category.L,
    default: category.estDefaut ?? false
  };
};
