import type { HomepageLink } from "./homepage-link.ts";
import type { Partner } from "./partner.ts";
import type { PartnerARD } from "./partner-ard.ts";

export type Homepage = Readonly<{
  partnerARD?: PartnerARD
  // NOTE: Not sure if we can have more data about Turboself than just SSO.
  partnerTurboself?: Partner

  links: Array<HomepageLink>
}>;
