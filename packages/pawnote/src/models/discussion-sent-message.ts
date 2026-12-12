import type { DiscussionMessage } from "./discussion-message.ts";

export type DiscussionSentMessage = DiscussionMessage & Readonly<{
  replyMessageID: string
  replyingTo?: DiscussionMessage
  transferredMessages: DiscussionMessage[]
}>;
