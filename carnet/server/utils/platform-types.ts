/** Value accepted by both SQLite and D1 bound parameters. */
export type Val = string | number | null
/** Common query contract used by request handlers and scheduled tasks. */
export interface Database {
  /** Execute writes atomically in the supplied order. */
  batch(statements: {
    sql: string
    args: Val[]
  }[]): Promise<void>
  /** Bind positional arguments and return all matching result rows. */
  rows<T>(sql: string, ...args: Val[]): Promise<T[]>
  /** Execute a single parameterized statement without returning rows. */
  run(sql: string, ...args: Val[]): Promise<void>
}
/** Private storage for attachment bytes, addressed by keys generated on the server. */
export interface FileStore {
  /**
   * Write the attachment bytes under a server-assigned storage key. Database ownership and
   * references are recorded separately.
   */
  put(key: string, bytes: Uint8Array): Promise<void>
  /** Resolve to undefined when the object no longer exists. */
  get(key: string): Promise<Uint8Array<ArrayBuffer> | undefined>
  /**
   * Remove the listed storage objects during cleanup or account deletion. Callers supply storage
   * keys, not attachment labels.
   */
  delete(keys: string[]): Promise<void>
}
