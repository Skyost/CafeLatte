import type { EntityKind } from "./entity-kind.ts";

export type DiscussionMessageRecipient = Readonly<{
  name: string
  kind: EntityKind
}>;
