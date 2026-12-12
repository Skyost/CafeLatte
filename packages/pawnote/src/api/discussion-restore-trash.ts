import { type Discussion, DiscussionCommand, type SessionHandle } from "../models/index.ts";
import { discussions } from "./discussions.ts";
import { discussionPostCommand } from "./private/discussion-post-command.ts";

export const discussionRestoreTrash = async (session: SessionHandle, discussion: Discussion): Promise<void> => {
  await discussionPostCommand(session, DiscussionCommand.Restore, {
    possessions: discussion.possessions
  });

  await discussions(session, discussion.cache);
};
