import { UnreachableError, type News, type NewsCategory, type SessionHandle } from "../models/index.ts";
import { decodeNewsInformation } from "./news-information.ts";
import { decodeNewsCategory } from "./news-category.ts";
import { decodeNewsSurvey } from "./news-survey.ts";

export const decodeNews = (news: any, session: SessionHandle): News => {
  const categories: NewsCategory[] = news.listeCategories.V.map(decodeNewsCategory);

  return {
    categories,
    items: news.listeModesAff[0].listeActualites.V.map((item: any) => {
      let decoder: typeof decodeNewsInformation | typeof decodeNewsSurvey;

      if (item.estInformation) decoder = decodeNewsInformation;
      else if (item.estSondage) decoder = decodeNewsSurvey;
      else throw new UnreachableError("decodeNews");

      return decoder(item, session, categories);
    })
  };
};
