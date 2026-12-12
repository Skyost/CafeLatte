import { type Discussion } from "./discussion.ts";
import type { DiscussionFolder } from "./discussion-folder.ts";

export type Discussions = Readonly<{
  folders: Array<DiscussionFolder>
  items: Array<Discussion>
}>;
