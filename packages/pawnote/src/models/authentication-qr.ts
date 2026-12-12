import type { AccountKind } from "./account-kind.ts";

export type AuthenticationQR = Readonly<{
  url: string
  token: string
  username: string
  kind: AccountKind
}>;
