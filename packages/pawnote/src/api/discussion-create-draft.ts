import { type Discussion, DiscussionCommand, type SessionHandle } from "../models/index.ts";
import { discussionPostCommand } from "./private/discussion-post-command.ts";
import { createEntityID } from "./helpers/entity-id.ts";
import { discussions } from "./discussions.ts";
import { discussionMessages } from "./discussion-messages.ts";

export const discussionCreateDraft = async (session: SessionHandle, discussion: Discussion, content: string, replyTo = discussion.messages?.defaultReplyMessageID): Promise<void> => {
  await discussionPostCommand(session, DiscussionCommand.brouillon, {
    id: createEntityID(),
    content,
    replyMessageID: replyTo
  });

  await discussions(session, discussion.cache);
  await discussionMessages(session, discussion);
};
