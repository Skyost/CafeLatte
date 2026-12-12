import { type NewsQuestionChoice } from "./news-question-choice.ts";
import { NewsQuestionKind } from "./news-question-kind.ts";
import { type Attachment } from "./attachment.ts";

export type NewsQuestion = Readonly<{
  id: string;
  position: number;
  kind: NewsQuestionKind;

  fullTitle: string;
  title: string;

  shouldRespectMaximumChoices: boolean;
  maximumChoices: number;
  maximumLength: number;

  attachments: Array<Attachment>;
  content: string;

  answerID: string;
  shouldAnswer: boolean;

  choices: Array<NewsQuestionChoice>;
}> & {
  selectedAnswers?: Array<number>;
  textInputAnswer?: string;
  answered: boolean;
  answerDate?: Date;
};
