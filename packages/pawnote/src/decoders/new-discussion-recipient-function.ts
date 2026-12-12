import type { NewDiscussionRecipientFunction } from "../models/index.ts";

export const decodeNewDiscussionRecipientFunction = (fn: any): NewDiscussionRecipientFunction => {
  return {
    id: fn.N,
    name: fn.L
  };
};
