import { RequestFN } from "../core/request-function.ts";
import { type Partner, type SessionHandle, TabLocation } from "../models/index.ts";
import { apiProperties } from "./private/api-properties.ts";

export const partnerURL = async (session: SessionHandle, partner: Partner): Promise<string> => {
  const properties = apiProperties(session);

  const request = new RequestFN(session, "SaisieURLPartenaire", {
    [properties.signature]: { onglet: TabLocation.Presence },

    [properties.data]: {
      SSO: partner.sso
    }
  });

  const response = await request.send();
  return response.data.RapportSaisie.urlSSO.V;
};
