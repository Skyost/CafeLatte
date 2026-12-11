/** A failed request, with optional instructions for renewing a teacher session. */
export class ApiError extends Error {
  readonly status: number
  readonly code?: string
  readonly portal?: string

  constructor(status: number, message: string, code?: string, portal?: string) {
    super(message)
    this.status = status
    this.code = code
    this.portal = portal
  }
}

/** The server has deferred this action while another journal exchange holds the account lock. */
export function isJournalBusy(error: unknown) {
  return error instanceof ApiError && error.code === 'journal_busy'
}

/** Explain connection failures without assuming that the user's internet connection is down. */
function connectionMessage() {
  return typeof navigator !== 'undefined' && navigator.onLine === false
    ? 'Vous êtes hors ligne. Reconnectez-vous pour joindre le carnet.'
    : 'Le serveur du carnet est momentanément injoignable. Réessayez dans un instant.'
}

/** Read both the response and its body inside the network boundary, including interrupted downloads. */
export async function readApiResponse<T>(request: Promise<Response>, binary: boolean): Promise<T> {
  try {
    const response = await request
    if (response.ok && binary) {
      if (response.headers.get('content-type')?.split(';')[0] !== 'application/octet-stream') {
        throw new ApiError(response.status, 'Le serveur n’a pas renvoyé le fichier demandé.')
      }
      return await response.blob() as T
    }
    if (response.status === 204) {
      return undefined as T
    }
    const raw = await response.text()
    let result
    try {
      result = JSON.parse(raw)
    }
    catch {
      // Reverse proxies often return an HTML error page during an outage.
    }
    if (!response.ok) {
      const detail = result?.data
      if (typeof detail?.message === 'string') {
        throw new ApiError(response.status, detail.message, detail.code, detail.portal)
      }
      if ([502, 503, 504].includes(response.status)) {
        throw new ApiError(response.status, connectionMessage(), 'connection')
      }
      throw new ApiError(response.status, response.status === 401
        ? 'Votre session a expiré. Reconnectez-vous au carnet.'
        : 'Le serveur n’a pas pu traiter la demande. Réessayez dans un instant.')
    }
    if (!result || typeof result !== 'object' || Array.isArray(result)) {
      throw new ApiError(response.status, 'La réponse du serveur est illisible. Actualisez le carnet puis réessayez.')
    }
    return result as T
  }
  catch (error) {
    if (error instanceof ApiError) {
      throw error
    }
    throw new ApiError(0, connectionMessage(), 'connection')
  }
}
