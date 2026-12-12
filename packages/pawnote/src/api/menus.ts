import { RequestFN } from "../core/request-function.ts";
import { decodeWeekMenu } from "../decoders/week-menu.ts";
import { encodePronoteDate } from "../encoders/pronote-date.ts";
import { TabLocation, type WeekMenu, type SessionHandle } from "../models/index.ts";
import { apiProperties } from "./private/api-properties.ts";

/**
 * Retrieve the week menu for a specific date.
 * @param session - The current session handle.
 * @param date - The date for which to retrieve the menus. Defaults to the current date.
 * @returns A promise that resolves to the week menu.
 */
export const menus = async (session: SessionHandle, date = new Date()): Promise<WeekMenu> => {
  const properties = apiProperties(session);

  const request = new RequestFN(session, "PageMenus", {
    [properties.signature]: { onglet: TabLocation.Menus },
    [properties.data]: {
      date: {
        _T: 7,
        V: encodePronoteDate(date)
      }
    }
  });

  const response = await request.send();
  return decodeWeekMenu(response.data[properties.data]);
};
