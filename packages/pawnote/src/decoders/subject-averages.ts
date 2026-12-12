import type { SubjectAverages } from "../models/index.ts";
import { decodeGradeValue } from "./grade-value.ts";
import { decodeSubject } from "./subject.ts";

export const decodeSubjectAverages = (average: any): SubjectAverages => {
  return {
    student: average.moyEleve && decodeGradeValue(average.moyEleve.V),
    outOf: average.baremeMoyEleve && decodeGradeValue(average.baremeMoyEleve.V),
    defaultOutOf: average.baremeMoyEleveParDefaut && decodeGradeValue(average.baremeMoyEleveParDefaut.V),
    class_average: average.moyClasse && decodeGradeValue(average.moyClasse.V),
    min: average.moyMin && decodeGradeValue(average.moyMin.V),
    max: average.moyMax && decodeGradeValue(average.moyMax.V),
    subject: decodeSubject(average),
    backgroundColor: average.couleur
  };
};
