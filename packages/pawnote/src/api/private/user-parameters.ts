import { RequestFN } from "../../core/request-function.ts";
import { decodeUserParameters } from "../../decoders/user-parameters.ts";
import type { SessionHandle } from "../../models/index.ts";
import { type UserParameters } from "../../models/user-parameters.ts";
import { apiProperties } from "./api-properties.ts";

export const userParameters = async (session: SessionHandle): Promise<UserParameters> => {
  const request = new RequestFN(session, "ParametresUtilisateur", {});
  const response = await request.send();
  return decodeUserParameters(response.data[apiProperties(session).data], session);
};
