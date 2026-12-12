import type { Partner } from "./partner.ts";
import type { PartnerARDWallet } from "./partner-ard-wallet.ts";

export type PartnerARD = Partner & Readonly<{
  canRefreshData: boolean
  wallets: PartnerARDWallet[]
}>;
