import type { H3Event } from 'h3'
import loadConfig from '../../cafe-latte.config'
import type { InstanceConfig } from '../config'

/** Resolve once per request or scheduled task, using that Worker's bindings when present. */
export function instanceConfig({ context }: Pick<H3Event, 'context'>): InstanceConfig {
  return context.cafeLatteConfig ??= loadConfig(context.cloudflare?.env ?? process.env)
}
