import { RequestFN } from "../core/request-function.ts";
import { decodeEvaluation } from "../decoders/evaluation.ts";
import { encodePeriod } from "../encoders/period.ts";
import { type Evaluation, type Period, type SessionHandle, TabLocation } from "../models/index.ts";
import { apiProperties } from "./private/api-properties.ts";

export const evaluations = async (session: SessionHandle, period: Period): Promise<Array<Evaluation>> => {
  const properties = apiProperties(session);

  const request = new RequestFN(session, "DernieresEvaluations", {
    [properties.signature]: { onglet: TabLocation.Evaluations },

    [properties.data]: {
      periode: encodePeriod(period)
    }
  });

  const response = await request.send();

  return response.data[properties.data].listeEvaluations.V
    .map(decodeEvaluation);
};
