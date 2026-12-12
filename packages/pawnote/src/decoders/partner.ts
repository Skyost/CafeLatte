import type { Partner } from "../models/index.ts";
export const decodePartner = (partner: any): Partner => ({ sso: partner.SSO });
