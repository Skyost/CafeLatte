import { type Discussion, DiscussionActionError, type DiscussionDraftMessage, type SessionHandle } from "../models/index.ts";
import { discussionPostCommand } from "./private/discussion-post-command.ts";
import { encodeDiscussionSendAction } from "../encoders/discussion-send-action.ts";
import { discussions } from "./discussions.ts";
import { discussionMessages } from "./discussion-messages.ts";

export const discussionSendDraft = async (session: SessionHandle, discussion: Discussion, draft: DiscussionDraftMessage, includeParentsAndStudents = false): Promise<void> => {
  if (typeof discussion.messages?.sendAction === "undefined")
    throw new DiscussionActionError();

  await discussionPostCommand(session, "", {
    button: encodeDiscussionSendAction(discussion.messages.sendAction, includeParentsAndStudents),
    content: draft.content,
    id: draft.possessionID,
    replyMessageID: draft.replyMessageID
  });

  await discussions(session, discussion.cache);
  await discussionMessages(session, discussion);
};
