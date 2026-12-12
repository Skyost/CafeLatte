import type { DiscussionFolderKind } from "./discussion-folder-kind.ts";

export type DiscussionFolder = Readonly<{
  id: string
  name: string
  kind: DiscussionFolderKind
}>;
