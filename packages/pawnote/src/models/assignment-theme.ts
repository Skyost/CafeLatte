import type { Subject } from "./subject.ts";

export type AssignmentTheme = Readonly<{
  id: string;
  name: string;
  subject: Subject;
}>;
