import type { DoubleAuthMode } from "./double-auth-mode.ts";
import type { PasswordRules } from "./password-rules.ts";

export type SecurityModal = Readonly<{
  availableSecurityModes: DoubleAuthMode[];
  defaultSecurityMode: DoubleAuthMode;
  passwordRules: PasswordRules;

  shouldCustomPassword: boolean;
  shouldCustomDoubleAuth: boolean;

  shouldEnterPIN: boolean;
  shouldEnterSource: boolean;

  /**
   * Should be internal use only.
   */
  context: {
    authentication: any,
    identity: any,
    initialUsername?: string
  }
}>;
