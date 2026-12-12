/** Bounds on authenticated provider session reuse within a server process. */
export interface SessionCacheOptions {
  /** Time a session stays reusable after its last successful use. */
  idle: number
  /** Maximum age of a session, however often it is used. */
  lifetime: number
  /** Maximum number of cached sessions. The oldest are dropped first. */
  limit: number
  /** Clock in milliseconds used to evaluate the idle and absolute deadlines. */
  now?: () => number
}

/**
 * Keeps signed-in provider sessions for a short time. Calls on one session run one after
 * another, because providers such as PRONOTE number their requests. A cached session that
 * fails with a server or network error is dropped and the work retried once on a new one.
 */
export function createSessionCache<S>({ idle, lifetime, limit, now = Date.now }: SessionCacheOptions) {
  interface Entry {
    version: string
    session: S
    idle: number
    until: number
    queue: Promise<unknown>
  }
  const entries = new Map<string, Entry>()
  const opening = new Map<string, { version: string | null | undefined, promise: Promise<Entry> }>()
  const rateLimits = new Map<string, { until: number, error: unknown }>()
  // PRONOTE keeps refusing for several minutes, and each new attempt extends the refusal.
  const rateLimitPause = 5 * 60_000

  async function request<T>(key: string, work: () => Promise<T>): Promise<T> {
    const blocked = rateLimits.get(key)
    if (blocked && now() < blocked.until) {
      throw blocked.error
    }
    if (blocked) {
      rateLimits.delete(key)
    }
    try {
      return await work()
    }
    catch (error) {
      if ((error as { statusCode?: number } | null)?.statusCode === 429) {
        if (!rateLimits.has(key) && rateLimits.size >= limit) {
          rateLimits.delete(rateLimits.keys().next().value!)
        }
        rateLimits.set(key, { until: now() + rateLimitPause, error })
      }
      throw error
    }
  }

  const usable = (entry: Entry, time: number) => time < entry.idle && time < entry.until
  function ready(session: S, version = ''): Entry {
    const time = now()
    return { version, session, idle: time + idle, until: time + lifetime, queue: Promise.resolve() }
  }
  // Client errors (4xx) describe the request, not the session.
  const keepsSession = (error: unknown) => {
    const status = (error as { statusCode?: number } | undefined)?.statusCode
    return status !== undefined && status < 500
  }
  function store(key: string, entry: Entry) {
    const time = now()
    for (const [other, old] of entries) {
      if (!usable(old, time)) {
        entries.delete(other)
      }
    }
    while (entries.size >= limit) {
      entries.delete(entries.keys().next().value!)
    }
    entries.set(key, entry)
  }
  async function run<T>(key: string, entry: Entry, work: (session: S) => Promise<T>) {
    const task = entry.queue.catch(() => {}).then(() => request(key, () => work(entry.session)))
    entry.queue = task
    try {
      const result = await task
      entry.idle = now() + idle
      return result
    }
    catch (error) {
      if (!keepsSession(error) && entries.get(key) === entry) {
        entries.delete(key)
      }
      throw error
    }
  }
  return {
    /** Reuse an interactive sign-in, superseding any earlier in-flight renewal. */
    remember(key: string, version: string, session: S) {
      opening.delete(key)
      entries.delete(key)
      store(key, ready(session, version))
    },
    /**
     * Runs work on the session cached for key, or on a new one from open.
     * version identifies the stored credentials. A different version ignores the cache.
     * open returns no version when its session must not be cached.
     */
    async use<T>(
      key: string,
      version: string | null | undefined,
      open: () => Promise<{ session: S, version?: string }>,
      work: (session: S) => Promise<T>
    ): Promise<T> {
      const cached = entries.get(key)
      if (cached && cached.version === version && usable(cached, now())) {
        try {
          return await run(key, cached, work)
        }
        catch (error) {
          if (keepsSession(error)) {
            throw error
          }
        }
      }
      else if (cached) {
        entries.delete(key)
      }
      let pending = opening.get(key)
      if (!pending || pending.version !== version) {
        const promise = request(key, open).then((opened) => {
          const entry = ready(opened.session, opened.version)
          if (opened.version && opening.get(key) === pending) {
            store(key, entry)
          }
          return entry
        })
        pending = { version, promise }
        opening.set(key, pending)
      }
      try {
        return run(key, await pending.promise, work)
      }
      finally {
        if (opening.get(key) === pending) {
          opening.delete(key)
        }
      }
    },
    /** Drop stored credentials and prevent an in-flight sign-in from repopulating them. */
    forget(matches: (key: string) => boolean) {
      for (const map of [entries, opening, rateLimits]) {
        for (const key of map.keys()) {
          if (matches(key)) {
            map.delete(key)
          }
        }
      }
    },
    get size() {
      return entries.size
    }
  }
}
