import type { NewsCategory, SessionHandle, NewsInformation } from "../models/index.ts";
import { decodeNewsItem } from "./news-item.ts";
import { decodeNewsQuestion } from "./news-question.ts";

export const decodeNewsInformation = (information: any, session: SessionHandle, categories: NewsCategory[]): NewsInformation => {
  return {
    is: "information",
    ...decodeNewsItem(information, categories),
    question: decodeNewsQuestion(information.listeQuestions.V[0], session),

    get attachments () {
      return this.question.attachments;
    },

    get acknowledged () {
      return this.question.answered;
    },

    get acknowledgedDate () {
      return this.question.answerDate;
    },

    get needToAcknowledge () {
      return this.question.shouldAnswer;
    },

    get content () {
      return this.question.content;
    }
  };
};
