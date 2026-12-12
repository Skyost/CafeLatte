import { type Discussion, DiscussionCommand, type SessionHandle } from "../models/index.ts";
import { discussions } from "./discussions.ts";
import { discussionPostCommand } from "./private/discussion-post-command.ts";

export const discussionDelete = async (session: SessionHandle, discussion: Discussion): Promise<void> => {
  await discussionPostCommand(session, DiscussionCommand.Delete, {
    possessions: discussion.possessions
  });

  // Will also remove the reference in the cache.
  await discussions(session, discussion.cache);
};
