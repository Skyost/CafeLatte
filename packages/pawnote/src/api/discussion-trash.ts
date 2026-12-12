import { type Discussion, DiscussionCommand, type SessionHandle } from "../models/index.ts";
import { discussions } from "./discussions.ts";
import { discussionPostCommand } from "./private/discussion-post-command.ts";

export const discussionTrash = async (session: SessionHandle, discussion: Discussion): Promise<void> => {
  await discussionPostCommand(session, DiscussionCommand.Trash, {
    possessions: discussion.possessions
  });

  await discussions(session, discussion.cache);
};
