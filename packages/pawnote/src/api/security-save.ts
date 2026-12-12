import { RequestFN } from "../core/request-function.ts";
import { DoubleAuthMode, DoubleAuthServerAction, type SecurityModal, type SessionHandle } from "../models/index.ts";
import { aesKeys } from "./private/keys.ts";
import { AES } from "./private/aes.ts";
import { apiProperties } from "./private/api-properties.ts";

export const securitySave = async (session: SessionHandle, handle: SecurityModal, options: {
  password?: string,
  deviceName?: string,
  pin?: string,
  mode?: DoubleAuthMode
}): Promise<void> => {
  const data: any = {
    action: DoubleAuthServerAction.csch_EnregistrerChoixUtilisateur
  };

  const keys = aesKeys(session);

  if (typeof options.mode === "number") {
    data.mode = options.mode;
  }

  if (options.password) {
    data.nouveauMDP = AES.encrypt(options.password, keys.key, keys.iv);
  }

  if (options.pin) {
    data.codePin = AES.encrypt(options.pin, keys.key, keys.iv);
  }

  if (options.deviceName) {
    data.avecIdentification = true;
    data.strIdentification = options.deviceName;
  }

  const properties = apiProperties(session);

  const request = new RequestFN(session, "SecurisationCompteDoubleAuth", {
    [properties.data]: data
  });

  const response = await request.send();
  const token = response.data[properties.data].jetonConnexionAppliMobile;

  if (token) { // update the token to use for refresh information generation
    handle.context.authentication.jetonConnexionAppliMobile = token;
  }
};
