import type { TimetableClass } from "./timetable-class.ts";

export type TimetableClassDetention = TimetableClass & Readonly<{
  is: "detention"

  title?: string
  personalNames: string[]
  teacherNames: string[]
  classrooms: string[]
}>;
