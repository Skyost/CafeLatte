import type { NewDiscussionRecipient, NewDiscussionRecipientSubject, NewDiscussionRecipientSubSubject } from "../models/index.ts";
import { decodeNewDiscussionRecipientFunction } from "./new-discussion-recipient-function.ts";
import { decodeNewDiscussionRecipientSubSubject } from "./new-discussion-recipient-sub-subject.ts";
import { decodeNewDiscussionRecipientSubject } from "./new-discussion-recipient-subject.ts";

export const decodeNewDiscussionRecipient = (recipient: any): NewDiscussionRecipient => {
  const subjects: NewDiscussionRecipientSubject[] = [];
  if (recipient.listeRessources) {
    const sub: NewDiscussionRecipientSubSubject[] = recipient.listeRessources.V
      .filter((r: any) => r.estUneSousMatiere)
      .map(decodeNewDiscussionRecipientSubSubject);

    for (const resource of recipient.listeRessources.V) {
      if (resource.estUneSousMatiere) continue;
      subjects.push(decodeNewDiscussionRecipientSubject(resource, sub.filter((s) => s.from === resource.L)));
    }
  }

  return {
    id: recipient.N,
    name: recipient.L,
    kind: recipient.G,

    subjects,
    function: recipient.fonction && decodeNewDiscussionRecipientFunction(recipient.fonction.V),
    isPrincipal: recipient.estPrincipal ?? false
  };
};
