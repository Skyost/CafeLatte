import type { NewsCategory } from "./news-category.ts";
import type { NewsInformation } from "./news-information.ts";
import type { NewsSurvey } from "./news-survey.ts";

export type News = Readonly<{
  categories: NewsCategory[];
  items: Array<NewsInformation | NewsSurvey>
}>;
