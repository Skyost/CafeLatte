import {
  BadCredentialsError,
  type InstanceParameters,
  type PasswordAuthenticationParams,
  type RefreshInformation,
  SecurityError,
  type SecurityModal,
  type SessionHandle,
  type TokenAuthenticationParams
} from "../../models/index.ts";
import {sessionInformation} from "../session-information.ts";
import {instanceParameters} from "../private/instance-parameters.ts";
import {cleanURL} from "./clean-url.ts";
import {identify} from "../private/identify.ts";
import forge from "node-forge";
import {AES} from "../private/aes.ts";
import {authenticate} from "../private/authenticate.ts";
import {userParameters} from "../private/user-parameters.ts";
import {decodeAuthenticationQr} from "../../decoders/authentication-qr.ts";
import {use} from "./use.ts";
import {securityCheckPIN} from "../security-check-pin.ts";
import {securitySource} from "../security-source.ts";
import {securitySave} from "../security-save.ts";

/**
 * base parameters for `sessionInformation` call.
 */
const BASE_PARAMS = {
  /** bypass the user-agent restriction */
  fd: 1,
  /** bypass the CAS if setup */
  login: true
};

/**
 * Logs in using user credentials.
 *
 * @param session - The current session handle.
 * @param auth - The authentication details including URL, username, password, account kind, device UUID, and optional navigator identifier.
 * @returns A promise resolving to the refreshed session information.
 */
export const loginCredentials = async (session: SessionHandle, auth: PasswordAuthenticationParams): Promise<RefreshInformation> => {
  const base = cleanURL(auth.url);

  const { information, version } = await sessionInformation({
    base,
    kind: auth.kind,
    cookies: [], // none
    params: {
      ...BASE_PARAMS,
      // bypasss delegation
      bydlg: "A6ABB224-12DD-4E31-AD3E-8A39A1C2C335"
    }
  }, session.fetcher);

  session.information = information;
  session.instance = { version } as InstanceParameters;
  session.instance = await instanceParameters(session, auth.navigatorIdentifier);

  const identity = await identify(session, {
    username: auth.username,
    deviceUUID: auth.deviceUUID,

    requestFirstMobileAuthentication: true,
    reuseMobileAuthentication: false,
    requestFromQRCode: false,
    useCAS: false
  });

  transformCredentials(auth, "password", identity);
  const key = createMiddlewareKey(identity, auth.username, auth.password);
  const solution = solveChallenge(session, identity, key);

  const authentication = await authenticate(session, solution);
  switchToAuthKey(session, authentication, key);

  return finishFirstLogin(session, authentication, identity, auth.username, auth.deviceUUID);
};

/**
 * Logs in using a token.
 *
 * @param session - The current session handle.
 * @param auth - The authentication details including URL, username, token, account kind, device UUID, and optional navigator identifier.
 * @returns A promise resolving to the refreshed session information.
 */
export const loginToken = async (session: SessionHandle, auth: TokenAuthenticationParams): Promise<RefreshInformation> => {
  const base = cleanURL(auth.url);

  const { information, version } = await sessionInformation({
    base,
    kind: auth.kind,
    cookies: ["appliMobile=1"],
    params: BASE_PARAMS
  }, session.fetcher);

  session.information = information;
  session.instance = { version } as InstanceParameters;
  session.instance = await instanceParameters(session, auth.navigatorIdentifier);

  const identity = await identify(session, {
    username: auth.username,
    deviceUUID: auth.deviceUUID,
    loginTokenSAV: auth.token,

    requestFirstMobileAuthentication: false,
    reuseMobileAuthentication: true,
    requestFromQRCode: false,
    useCAS: false
  });

  transformCredentials(auth, "token", identity);
  const key = createMiddlewareKey(identity, auth.username, auth.token);

  const challenge = solveChallenge(session, identity, key);
  const authentication = await authenticate(session, challenge);
  switchToAuthKey(session, authentication, key);

  if (hasSecurityModal(authentication)) {
    throw new SecurityError(authentication, identity, auth.username);
  }

  return finishLoginManually(session, authentication, identity, auth.username);
};

/**
 * Logs in using a QR code.
 *
 * @param session - The current session handle.
 * @param info - The authentication information including device UUID, PIN, QR code data, and optional navigator identifier.
 * @returns A promise resolving to the refreshed session information.
 */
export const loginQrCode = async (session: SessionHandle, info: {
  deviceUUID: string
  pin: string
  qr: any
  navigatorIdentifier?: string
}): Promise<RefreshInformation> => {
  const qr = decodeAuthenticationQr(info.qr);
  const pin = forge.util.createBuffer(info.pin);

  const read = (prop: "token" | "username") => AES.decrypt(forge.util.encodeUtf8(qr[prop]), pin, forge.util.createBuffer());

  const auth = {
    username: read("username"),
    token: read("token")
  };

  const { information, version } = await sessionInformation({
    base: qr.url,
    kind: qr.kind,
    cookies: ["appliMobile=1"],
    params: BASE_PARAMS
  }, session.fetcher);

  session.information = information;
  session.instance = { version } as InstanceParameters;
  session.instance = await instanceParameters(session, info.navigatorIdentifier);

  const identity = await identify(session, {
    username: auth.username,
    deviceUUID: info.deviceUUID,

    requestFirstMobileAuthentication: true,
    reuseMobileAuthentication: false,
    requestFromQRCode: true,
    useCAS: false
  });

  transformCredentials(auth, "token", identity);
  const key = createMiddlewareKey(identity, auth.username, auth.token);

  const challenge = solveChallenge(session, identity, key);
  const authentication = await authenticate(session, challenge);
  switchToAuthKey(session, authentication, key);

  return finishFirstLogin(session, authentication, identity, auth.username, info.deviceUUID);
};

/**
 * Finishes a first login, switching to the token when a security modal is requested.
 * Some portals issue the first token only after the security prompt is completed.
 *
 * @param session - The current session handle.
 * @param authentication - The authentication object returned from the `authenticate()` function.
 * @param identity - The identity object returned from the `identify()` function.
 * @param username - The username used for login.
 * @param deviceUUID - The device UUID used for login.
 * @returns A promise resolving to the refreshed session information.
 */
const finishFirstLogin = (session: SessionHandle, authentication: any, identity: any, username: string, deviceUUID: string): Promise<RefreshInformation> => {
  if (!hasSecurityModal(authentication)) {
    return finishLoginManually(session, authentication, identity, username);
  }

  const token = authentication.jetonConnexionAppliMobile;
  if (!token) {
    throw new SecurityError(authentication, identity, username);
  }

  return loginToken(session, {
    url: session.information.url,
    kind: session.information.accountKind,
    username: identity.login ?? username,
    token,
    deviceUUID,
    navigatorIdentifier: session.instance.navigatorIdentifier
  });
};

/**
 * Creates a middleware key for authentication.
 *
 * @param identity - The identity object returned from the `identify()` function.
 * @param username - The username to authenticate with.
 * @param mod - The password or token used for authentication.
 * @returns A buffer containing the middleware key.
 */
const createMiddlewareKey = (identity: any, username: string, mod: string): forge.util.ByteStringBuffer => {
  const hash = forge.md.sha256.create()
    .update(identity.alea ?? "")
    .update(forge.util.encodeUtf8(mod))
    .digest()
    .toHex()
    .toUpperCase();

  return new forge.util.ByteStringBuffer(forge.util.encodeUtf8(username.toLowerCase() + hash));
};

/**
 * Transforms the credentials based on the identity's compatibility modes.
 *
 * @param auth - The authentication object containing username, token, or password.
 * @param modProperty - The property to modify, either "token" or "password".
 * @param identity - The identity object returned from the `identify()` function.
 */
const transformCredentials = (auth: { username: string, token?: string, password?: string }, modProperty: "token" | "password", identity: any): void => {
  if (identity.modeCompLog === 1) {
    auth.username = auth.username.toLowerCase();
  }

  if (identity.modeCompMdp === 1) {
    auth[modProperty] = auth[modProperty]!.toLowerCase();
  }
};

/**
 * Resolves the authentication challenge.
 *
 * @param session - The current session handle containing session information.
 * @param identity - The identity object returned from the `identify()` function.
 * @param key - The middleware key used for decryption.
 * @returns The encrypted solution to the challenge.
 * @throws `BadCredentialsError` if the challenge cannot be solved.
 */
const solveChallenge = (session: SessionHandle, identity: any, key: forge.util.ByteStringBuffer): string => {
  try {
    const iv = forge.util.createBuffer(session.information.aesIV);
    const challenge = new forge.util.ByteStringBuffer(forge.util.encodeUtf8(identity.challenge));
    const md5Key = forge.md.md5.create().update(key.bytes()).digest();
    const md5iv = forge.md.md5.create().update(iv.bytes()).digest();

    const crypter = forge.cipher.createCipher("AES-CBC", md5Key);
    crypter.start({iv: md5iv});
    crypter.update(challenge);
    crypter.finish();
    return crypter.output.toHex();
  }
  catch {
    throw new BadCredentialsError();
  }
};

/**
 * Switches the session to use the authentication key.
 *
 * @param session - The current session handle containing session information.
 * @param authentication - The authentication object returned from the `authenticate()` function.
 * @param key - The middleware key used for decryption.
 * @returns {void}
 */
const switchToAuthKey = (session: SessionHandle, authentication: any, key: forge.util.ByteStringBuffer): void => {
  const iv = forge.util.createBuffer(session.information.aesIV);
  const authKeyDecrypted = AES.decrypt(authentication.cle, key, iv);
  session.information.aesKey = authKeyDecrypted.split(",").map((char) => String.fromCharCode(parseInt(char))).join("");
};

/**
 * Checks if the authentication response contains a security modal.
 *
 * @param authentication - The authentication object returned from the `authenticate()` function.
 * @returns `true` if a security modal is present, otherwise `false`.
 */
const hasSecurityModal = (authentication: any): boolean => Boolean(authentication.actionsDoubleAuth);

/**
 * Completes the login process manually.
 *
 * @param session - The current session handle.
 * @param authentication - The authentication object returned from the `authenticate()` function.
 * @param identity - The identity object returned from the `identify()` function.
 * @param [initialUsername] - The initial username used for login.
 * @returns A promise resolving to the refreshed session information.
 */
export const finishLoginManually = async (session: SessionHandle, authentication: any, identity: any, initialUsername?: string): Promise<RefreshInformation> => {
  const refresh: RefreshInformation = {
    token: authentication.jetonConnexionAppliMobile,
    username: identity.login ?? initialUsername,
    kind: session.information.accountKind,
    url: session.information.url,
    navigatorIdentifier: session.instance.navigatorIdentifier
  };

  // The old token is already invalid even if the profile request fails.
  await session.onRefresh?.(refresh);

  session.user = await userParameters(session);
  use(session, 0); // default to first resource.

  return refresh;
};

/**
 * Completes a device security prompt in the original session.
 *
 * @param session - The session that received the security modal.
 * @param modal - The security modal carried by the `SecurityError`.
 * @param deviceName - The name to register for this device.
 * @param [pin] - The PIN, when the modal requires one.
 * @returns The refreshed session information, or `null` when the PIN is missing or rejected.
 */
export const finishDeviceLogin = async (session: SessionHandle, modal: SecurityModal, deviceName: string, pin?: string): Promise<RefreshInformation | null> => {
  if (modal.shouldEnterPIN && (!pin || !(await securityCheckPIN(session, pin)))) {
    return null;
  }

  await securitySource(session, deviceName);
  await securitySave(session, modal, {
    ...(modal.shouldEnterPIN && { pin }),
    deviceName
  });

  const { authentication, identity, initialUsername } = modal.context;
  return finishLoginManually(session, authentication, identity, initialUsername);
};
