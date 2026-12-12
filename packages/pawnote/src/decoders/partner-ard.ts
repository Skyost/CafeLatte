import type { PartnerARD } from "../models/index.ts";
import { decodePartnerARDWallet } from "./partner-ard-wallet.ts";
import { decodePartner } from "./partner.ts";

export const decodePartnerARD = (partner: any): PartnerARD => {
  return {
    ...decodePartner(partner),
    canRefreshData: partner.avecActualisation,
    wallets: partner.porteMonnaie.V.map(decodePartnerARDWallet)
  };
};
