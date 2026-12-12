import { TabLocation, type SessionHandle, type Timetable } from "../models/index.ts";
import { propertyCaseInsensitive } from "./private/property-case-insensitive.ts";
import { RequestFN } from "../core/request-function.ts";
import { encodeUserResource } from "../encoders/user-resource.ts";
import { decodeTimetable } from "../decoders/timetable.ts";
import { encodePronoteDate } from "../encoders/pronote-date.ts";
import { apiProperties } from "./private/api-properties.ts";

export const requestTimetable = async (session: SessionHandle, additional = {}): Promise<any> => {
  const properties = apiProperties(session);

  const request = new RequestFN(session, "PageEmploiDuTemps", {
    [properties.signature]: { onglet: TabLocation.Timetable },

    [properties.data]: {
      estEDTAnnuel: false,
      estEDTPermanence: false,

      avecAbsencesEleve: false,
      avecRessourcesLibrePiedHoraire: false,

      avecAbsencesRessource: true,
      avecInfosPrefsGrille: true,
      avecConseilDeClasse: true,
      avecCoursSortiePeda: true,
      avecDisponibilites: true,
      avecRetenuesEleve: true,

      edt: { G: 16, L: "Emploi du temps" },

      ...propertyCaseInsensitive("ressource", encodeUserResource(session.userResource)),
      ...additional
    }
  });

  const response = await request.send();
  return response.data[properties.data];
};

const timetable = async (session: SessionHandle, additional = {}): Promise<Timetable> => {
  return decodeTimetable(await requestTimetable(session, additional), session);
};

export const timetableFromWeek = async (session: SessionHandle, weekNumber: number): Promise<Timetable> => {
  return timetable(session, propertyCaseInsensitive("numeroSemaine", weekNumber));
};

export const timetableFromIntervals = async (session: SessionHandle, startDate: Date, endDate?: Date): Promise<Timetable> => {
  return timetable(session, {
    ...propertyCaseInsensitive("dateDebut", {
      _T: 7,
      V: encodePronoteDate(startDate)
    }),

    ...(endDate && propertyCaseInsensitive("dateFin", {
      _T: 7,
      V: encodePronoteDate(endDate)
    }))
  });
};
