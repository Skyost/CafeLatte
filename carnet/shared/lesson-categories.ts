/** Type last observed on one PRONOTE content block. */
export interface LessonCategory {
  /** Hashed block identifier used by pending edits. */
  key: string
  /** Block title as reported by the provider. */
  title: string
  /** Category label as reported by the school. */
  name: string
}

/** Suggested category labels when editing a local draft. */
export const commonLessonCategories = ['Cours', 'Travaux pratiques', 'Travaux dirigés', 'Devoir sur table']
/** Accept a nonempty category label within the storage limit. */
export const validCategoryName = (value: unknown): value is string =>
  typeof value === 'string' && !!value.trim() && value.length <= 200

/** Check category identities, titles and labels received for a lesson. */
export function validCategoryBlocks(value: unknown): value is LessonCategory[] {
  return Array.isArray(value) && value.length <= 100 && value.every(b =>
    b && typeof b.key === 'string' && /^[a-f0-9]{1,8}$/.test(b.key)
    && typeof b.title === 'string' && b.title.length <= 1000 && validCategoryName(b.name))
}
/** Check the bounded list of distinct choices for the category selector. */
export function validCategoryOptions(value: unknown): value is string[] {
  return Array.isArray(value) && value.length <= 250 && value.every(validCategoryName) && new Set(value).size === value.length
}
