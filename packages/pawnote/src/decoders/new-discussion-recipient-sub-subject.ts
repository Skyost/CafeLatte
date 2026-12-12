import type { NewDiscussionRecipientSubSubject } from "../models/index.ts";

export const decodeNewDiscussionRecipientSubSubject = (sub: any): NewDiscussionRecipientSubSubject => {
  return {
    id: sub.N,
    name: sub.L,
    from: sub.libelleMatiere
  };
};
