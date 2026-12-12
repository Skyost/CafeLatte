import { RequestFN } from "../core/request-function.ts";
import { decodeNews } from "../decoders/news.ts";
import { encodeDomain } from "../encoders/domain.ts";
import { type News, type SessionHandle, TabLocation } from "../models/index.ts";
import { apiProperties } from "./private/api-properties.ts";

export const news = async (session: SessionHandle): Promise<News> => {
  const properties = apiProperties(session);

  const request = new RequestFN(session, "PageActualites", {
    [properties.signature]: { onglet: TabLocation.News },

    [properties.data]: {
      modesAffActus: {
        _T: 26,
        V: encodeDomain([0])
      }
    }
  });

  const response = await request.send();
  return decodeNews(response.data[properties.data], session);
};
