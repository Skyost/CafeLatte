import { createRequire } from 'node:module'
import type { TDocumentDefinitions } from 'pdfmake/interfaces'

/** Stand-in for the browser pdfmake build that renders the same document with Node. */
const require = createRequire(import.meta.url)
const pdfmake = require('pdfmake') as {
  sharedVirtualfs: { writeFileSync(name: string, content: Buffer): void }
  addFonts(fonts: object): void
  setUrlAccessPolicy(policy: () => boolean): void
  setLocalAccessPolicy(policy: () => boolean): void
  createPdf(document: TDocumentDefinitions): { getBuffer(): Promise<Buffer> }
}

/** Definition of the PDF selected after any layout adjustments. */
let selected: TDocumentDefinitions
/**
 * Return the document definition captured by the most recent getBlob call so tests can inspect the
 * chosen print layout.
 */
export function selectedDocument() {
  return selected
}

pdfmake.setUrlAccessPolicy(() => false)
pdfmake.setLocalAccessPolicy(() => false)
// The browser build ships Roboto as its default font.
pdfmake.addFonts({
  Roboto: {
    normal: 'Roboto-Regular.ttf',
    bold: 'Roboto-Medium.ttf',
    italics: 'Roboto-Italic.ttf',
    bolditalics: 'Roboto-MediumItalic.ttf'
  }
})

/**
 * Browser-compatible PDF test adapter. Register in-memory fonts and produce a real PDF buffer or
 * Blob without fetching external resources.
 */
export default {
  addVirtualFileSystem(files: Record<string, string>) {
    for (const [name, content] of Object.entries(files)) {
      pdfmake.sharedVirtualfs.writeFileSync(name, Buffer.from(content, 'base64'))
    }
  },
  addFonts: (fonts: object) => pdfmake.addFonts(fonts),
  createPdf(document: TDocumentDefinitions) {
    const output = pdfmake.createPdf(document)
    return {
      getBuffer: () => output.getBuffer(),
      async getBlob() {
        selected = document
        return new Blob([new Uint8Array(await output.getBuffer())], { type: 'application/pdf' })
      }
    }
  }
}
