import { RequestFN } from "../core/request-function.ts";
import { decodeNotebook } from "../decoders/notebook.ts";
import { encodePeriod } from "../encoders/period.ts";
import { encodePronoteDate } from "../encoders/pronote-date.ts";
import { type SessionHandle, type Notebook, type Period, TabLocation } from "../models/index.ts";
import { apiProperties } from "./private/api-properties.ts";

export const notebook = async (session: SessionHandle, period: Period): Promise<Notebook> => {
  const properties = apiProperties(session);

  const request = new RequestFN(session, "PagePresence", {
    [properties.signature]: { onglet: TabLocation.Notebook },

    [properties.data]: {
      periode: encodePeriod(period),

      DateDebut: {
        _T: 7,
        V: encodePronoteDate(period.startDate)
      },

      DateFin: {
        _T: 7,
        V: encodePronoteDate(period.endDate)
      }
    }
  });

  const response = await request.send();
  return decodeNotebook(response.data[properties.data], session);
};
