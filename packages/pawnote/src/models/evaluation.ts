import type { Skill } from "./skill.ts";
import type { Subject } from "./subject.ts";

export type Evaluation = Readonly<{
  name: string;
  id: string;
  teacher: string;
  coefficient: number;
  description: string;
  subject: Subject;
  /** @example ["Cycle 4"] */
  levels: Array<string>;
  skills: Array<Skill>;
  date: Date;
}>;
