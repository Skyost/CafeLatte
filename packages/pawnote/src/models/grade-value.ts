import type { GradeKind } from "./grade-kind.ts";

export type GradeValue = Readonly<{
  kind: GradeKind
  points: number
}>;
