import type { NewsQuestionChoice } from "../models/index.ts";

export const decodeNewsQuestionChoice = (choice: any): NewsQuestionChoice => {
  return {
    value: choice.L,
    position: choice.rang,
    isTextInput: !!choice.estReponseLibre
  };
};
