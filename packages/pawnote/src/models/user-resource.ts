import type { Attachment } from "./attachment.ts";
import type { Tab } from "./tab.ts";
import type { TabLocation } from "./tab-location.ts";

export type UserResource = Readonly<{
  id: string
  kind: number
  name: string
  className?: string
  establishmentName: string
  profilePicture: Attachment | null
  isDirector: boolean
  isDelegate: boolean
  isMemberCA: boolean
  tabs: Map<TabLocation, Tab>
}>;
