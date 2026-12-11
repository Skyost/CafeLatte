import type { H3Event } from 'h3'
import { accountWriteGuard } from '../utils/account-deletion'
import type { Val, Database } from '../utils/platform-types'

interface D1Statement {
  bind(...args: Val[]): D1Statement
  all<T>(): Promise<{ results: T[] }>
  run(): Promise<unknown>
}
/** Source used for per-address login throttling on this platform. */
export function clientAddress(event: H3Event) {
  return getHeader(event, 'cf-connecting-ip') || 'local'
}
/** Adapt the D1 database bound to the current request or scheduled task. */
export async function database(event: Pick<H3Event, 'context'>): Promise<Database> {
  const db = event.context.cloudflare?.env?.DATABASE as
    { prepare(sql: string): D1Statement, batch<T>(statements: D1Statement[]): Promise<{ results: T[] }[]> } | undefined
  if (!db) {
    throw createError({ statusCode: 503, statusMessage: 'Database unavailable' })
  }
  function statement(sql: string, args: Val[]) {
    const query = db!.prepare(sql)
    return args.length ? query.bind(...args) : query
  }
  const guards = () => accountWriteGuard(event.context.notebookId).map(row => statement(row.sql, row.args))
  return {
    async batch(rows) {
      await db.batch([...guards(), ...rows.map(row => statement(row.sql, row.args))])
    },
    async rows<T>(sql: string, ...args: Val[]) {
      const query = statement(sql, args)
      if (event.context.notebookId && !/^\s*SELECT\b/i.test(sql)) {
        return (await db.batch<T>([...guards(), query])).at(-1)!.results
      }
      return (await query.all<T>()).results
    },
    async run(sql: string, ...args: Val[]) {
      const query = statement(sql, args)
      if (event.context.notebookId) {
        await db.batch([...guards(), query])
      }
      else {
        await query.run()
      }
    }
  }
}
