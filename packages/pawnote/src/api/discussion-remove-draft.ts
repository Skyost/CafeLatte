import { type Discussion, DiscussionCommand, type DiscussionDraftMessage, type DiscussionMessages, type SessionHandle } from "../models/index.ts";
import { discussionPostCommand } from "./private/discussion-post-command.ts";
import { discussions } from "./discussions.ts";
import { discussionMessages } from "./discussion-messages.ts";

export const discussionRemoveDraft = async (session: SessionHandle, discussion: Discussion, draft: DiscussionDraftMessage): Promise<void> => {
  await discussionPostCommand(session, DiscussionCommand.Delete, {
    possessions: [{ N: draft.possessionID }]
  });

  await discussions(session, discussion.cache);
  await discussionMessages(session, discussion);
};
