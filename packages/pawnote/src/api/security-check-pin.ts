import { RequestFN } from "../core/request-function.ts";
import { DoubleAuthServerAction, type SessionHandle } from "../models/index.ts";
import { aesKeys } from "./private/keys.ts";
import { AES } from "./private/aes.ts";
import { apiProperties } from "./private/api-properties.ts";

export const securityCheckPIN = async (session: SessionHandle, pin: string): Promise<boolean> => {
  const properties = apiProperties(session);
  const keys = aesKeys(session);

  const request = new RequestFN(session, "SecurisationCompteDoubleAuth", {
    [properties.data]: {
      action: DoubleAuthServerAction.csch_VerifierPIN,
      codePin: AES.encrypt(pin, keys.key, keys.iv)
    }
  });

  const response = await request.send();
  return response.data[properties.data].result;
};
