export const LoginKind = {
  Normal: 0,
  Light: 1
} as const;

export type LoginKind = typeof LoginKind[keyof typeof LoginKind];
