import type { TimetableClassActivity } from "./timetable-class-activity.ts";
import type { TimetableClassDetention } from "./timetable-class-detention.ts";
import type { TimetableClassLesson } from "./timetable-class-lesson.ts";

export type Timetable = Readonly<{
  classes: Array<TimetableClassLesson | TimetableClassActivity | TimetableClassDetention>;
  absences: any; // TODO
  withCanceledClasses: boolean
}>;
