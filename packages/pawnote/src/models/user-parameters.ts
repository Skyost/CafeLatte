import type { UserAuthorizations } from "./user-authorizations.ts";
import type { UserResource } from "./user-resource.ts";

export type UserParameters = Readonly<{
  id: string
  kind: number
  name: string

  authorizations: UserAuthorizations
  resources: Array<UserResource>
}>;
