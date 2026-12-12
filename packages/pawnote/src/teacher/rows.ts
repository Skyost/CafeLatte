/** A plain object read from a PRONOTE response. */
export type Row = Record<string, unknown>;

/** Return the value when it is a plain object. */
export const row = (value: unknown): Row | undefined =>
  value !== null && typeof value === "object" && !Array.isArray(value) ? value as Row : undefined;

/** Return the content of a `{ V }` wrapper. */
export const unwrap = (value: unknown): unknown => row(value)?.V;

/** Return the content of a `{ V }` wrapper, or the value itself when it is not wrapped. */
export const valueOf = (value: unknown): unknown => row(value)?.V ?? value;

/** Return a wrapped list whose items are all objects. */
export function list(value: unknown): Row[] | undefined {
  const values = unwrap(value);
  return Array.isArray(values) && values.every((item) => !!row(item)) ? values : undefined;
}

/** Return a list of objects, wrapped or not. The planning mixes both forms. */
export function rows(value: unknown): Row[] | undefined {
  const values = valueOf(value);
  return Array.isArray(values) && values.every((item) => !!row(item)) ? values : undefined;
}
