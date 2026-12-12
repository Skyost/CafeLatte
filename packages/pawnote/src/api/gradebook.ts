import { RequestFN } from "../core/request-function.ts";
import { encodePeriod } from "../encoders/period.ts";
import { type Period, type SessionHandle, TabLocation } from "../models/index.ts";
import { apiProperties } from "./private/api-properties.ts";

import { decodeGradeBook } from "../decoders/gradebook.ts";
import { type GradeBook } from "../models/gradebook.ts";

export const gradebook = async (session: SessionHandle, period: Period): Promise<GradeBook> => {
  const properties = apiProperties(session);

  period = {...period, kind: 2};

  const request = new RequestFN(session, "PageBulletins", {
    [properties.data]: {
      classe: {},
      eleve: {},
      periode: encodePeriod(period)
    },
    [properties.signature]: { onglet: TabLocation.Gradebook }
  });

  const response = await request.send();
  return await decodeGradeBook(session, period, response.data[properties.data]);
};
