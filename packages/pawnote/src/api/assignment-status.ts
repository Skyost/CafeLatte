import { RequestFN } from "../core/request-function.ts";
import { EntityState, type SessionHandle, TabLocation } from "../models/index.ts";
import { apiProperties } from "./private/api-properties.ts";

export const assignmentStatus = async (session: SessionHandle, assignmentID: string, done: boolean): Promise<void> => {
  const properties = apiProperties(session);

  const request = new RequestFN(session, "SaisieTAFFaitEleve", {
    [properties.signature]: { onglet: TabLocation.Assignments },

    [properties.data]: {
      listeTAF: [{
        E: EntityState.MODIFICATION,
        TAFFait: done,
        N: assignmentID
      }]
    }
  });

  await request.send();
};
