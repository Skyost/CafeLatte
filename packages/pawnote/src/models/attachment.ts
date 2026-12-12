import type { AttachmentKind } from "./attachment-kind.ts";

export type Attachment = Readonly<{
  kind: AttachmentKind
  name: string
  url: string
  id: string
}>;
