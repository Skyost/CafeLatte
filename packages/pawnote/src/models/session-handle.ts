import type { Fetcher } from "@literate.ink/utilities";
import type { Queue } from "../api/private/queue.ts";
import type { SessionInformation } from "./session-information.ts";
import type { UserParameters } from "./user-parameters.ts";
import type { InstanceParameters } from "./instance-parameters.ts";
import type { RefreshInformation } from "./refresh-information.ts";
import { type UserResource } from "./user-resource.ts";

export type SessionHandle = {
  /**
   * Equivalent of a PRONOTE session.
   * Contains metadata, AES keys, RSA modulus, and more.
   */
  information: SessionInformation
  instance: InstanceParameters
  user: UserParameters

  /**
   * Can be updated with the `pronote.use(number | UserResource)` method.
   * @default user.resources[0] // first resource from the user
   */
  userResource: UserResource

  readonly queue: Queue
  readonly fetcher: Fetcher

  presence: null | ReturnType<typeof setInterval>

  /** Persist a rotated device token before requesting the user profile. */
  onRefresh?: (refresh: RefreshInformation) => Promise<void>
};
