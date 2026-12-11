import type { ErrorEvent } from '@sentry/core'

/** Capture code failures without instrumenting notebook requests or session identity. */
export const diagnosticCollection = {
  userInfo: false,
  cookies: false,
  httpHeaders: false,
  httpBodies: [],
  urlQueryParams: false,
  stackFrameVariables: false
}

/** Keep code locations for grouping errors. Messages, URLs, request data and scope may contain notebook content. */
export function diagnosticEvent(event: ErrorEvent, component: 'navigateur' | 'serveur'): ErrorEvent | null {
  const exceptions = event.exception?.values
  if (!exceptions?.length) {
    return null
  }
  return {
    type: undefined,
    event_id: event.event_id,
    timestamp: event.timestamp,
    level: 'error',
    platform: 'javascript',
    tags: {
      component
    },
    exception: {
      values: exceptions.map(({ type, stacktrace }) => ({
        type: type && /^(?:Type|Range|Reference|Syntax|URI|Eval|Aggregate|H3)?Error$/.test(type) ? type : 'Error',
        value: 'Erreur du carnet · ' + component,
        stacktrace: {
          frames: stacktrace?.frames?.map((frame) => {
            const file = frame.filename?.split(/[?#]/, 1)[0]?.split(/[/\\]/).pop()
            return {
              filename: file && /^[\w.-]+\.(?:[cm]?js|ts|vue)$/.test(file) ? 'app:///' + file : undefined,
              function: frame.function && /^[\w.$<> -]{1,100}$/.test(frame.function) ? frame.function : undefined,
              lineno: frame.lineno,
              colno: frame.colno
            }
          })
        }
      }))
    }
  }
}
