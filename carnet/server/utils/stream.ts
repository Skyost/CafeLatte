/** Read a stream up to a byte limit, cancelling the producer if it exceeds the limit. */
export async function limitedBytes(stream: ReadableStream<Uint8Array> | null | undefined, limit: number) {
  const parts: Uint8Array[] = []
  let total = 0
  if (stream) {
    const reader = stream.getReader()
    try {
      for (;;) {
        const { value, done } = await reader.read()
        if (done) {
          break
        }
        total += value.byteLength
        if (total > limit) {
          await reader.cancel()
          problem(413, 'Le fichier est trop volumineux.')
        }
        parts.push(value)
      }
    }
    finally {
      reader.releaseLock()
    }
  }
  const bytes = new Uint8Array(total)
  let offset = 0
  for (const part of parts) {
    bytes.set(part, offset)
    offset += part.byteLength
  }
  return bytes
}
/** Decode a size-limited response as UTF-8. */
export async function limitedText(stream: ReadableStream<Uint8Array> | null | undefined, limit: number) {
  return new TextDecoder().decode(await limitedBytes(stream, limit))
}
