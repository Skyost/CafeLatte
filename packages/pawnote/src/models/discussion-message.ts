import { type Attachment } from "./attachment.ts";
import { type DiscussionMessageRecipient } from "./discussion-message-recipient.ts";

export type DiscussionMessage = Readonly<{
  id: string
  content: string
  creationDate: Date
  /**
   * When undefined, the author is the user itself.
   */
  author?: DiscussionMessageRecipient
  /**
   * When undefined, the receiver is the user itself.
   */
  receiver?: DiscussionMessageRecipient
  partialVisibility: boolean
  amountOfRecipients: number
  files: Attachment[]
}>;
