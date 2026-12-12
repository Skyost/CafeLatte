import type { Grade } from "./grade.ts";
import type { GradeValue } from "./grade-value.ts";
import type { SubjectAverages } from "./subject-averages.ts";

export type GradesOverview = Readonly<{
  subjectsAverages: SubjectAverages[]
  overallAverage?: GradeValue
  classAverage?: GradeValue
  grades: Grade[]
}>;
