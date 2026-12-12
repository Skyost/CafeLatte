import type { PasswordRules } from "../models/index.ts";
import { decodeDomain } from "./domain.ts";

export const decodePasswordRules = (rules: any): PasswordRules => {
  return {
    maxLength: rules.max,
    minLength: rules.min,
    rules: decodeDomain(rules.regles.V)
  };
};
