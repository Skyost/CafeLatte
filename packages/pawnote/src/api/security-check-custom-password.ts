import { RequestFN } from "../core/request-function.ts";
import { DoubleAuthServerAction, type SessionHandle } from "../models/index.ts";
import { aesKeys } from "./private/keys.ts";
import { AES } from "./private/aes.ts";
import { apiProperties } from "./private/api-properties.ts";

export const securityCheckCustomPassword = async (session: SessionHandle, newPassword: string): Promise<boolean> => {
  const properties = apiProperties(session);
  const keys = aesKeys(session);

  const request = new RequestFN(session, "SecurisationCompteDoubleAuth", {
    [properties.data]: {
      action: DoubleAuthServerAction.csch_VerifierMotDePassePersonnalise,
      nouveauMDP: AES.encrypt(newPassword, keys.key, keys.iv)
    }
  });

  const response = await request.send();
  return response.data[properties.data].result;
};
