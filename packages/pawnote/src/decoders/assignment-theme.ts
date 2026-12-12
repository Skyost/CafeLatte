import type { AssignmentTheme } from "../models/index.ts";
import { decodeSubject } from "./subject.ts";

export const decodeAssignmentTheme = (theme: any): AssignmentTheme => ({
  id: theme.N,
  name: theme.L,
  subject: decodeSubject(theme.Matiere.V)
});
