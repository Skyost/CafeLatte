import { createRequire } from 'node:module'
import type { TDocumentDefinitions } from 'pdfmake/interfaces'

/** Stand-in for the browser pdfmake build that renders with Node and keeps the downloaded document. */
const require = createRequire(import.meta.url)
const pdfmake = require('pdfmake') as {
  sharedVirtualfs: { writeFileSync(name: string, content: Buffer): void }
  addFonts(fonts: object): void
  setUrlAccessPolicy(policy: () => boolean): void
  setLocalAccessPolicy(policy: () => boolean): void
  createPdf(document: TDocumentDefinitions): { getBuffer(): Promise<Buffer> }
}

/** The document passed to the last `download` call, with its rendered bytes and file name. */
export const downloads: { document: TDocumentDefinitions, buffer: Buffer, name: string }[] = []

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

export default {
  addVirtualFileSystem(files: Record<string, string>) {
    for (const [name, content] of Object.entries(files))
      pdfmake.sharedVirtualfs.writeFileSync(name, Buffer.from(content, 'base64'))
  },
  addFonts: (fonts: object) => pdfmake.addFonts(fonts),
  createPdf(document: TDocumentDefinitions) {
    const output = pdfmake.createPdf(document)
    return {
      getBuffer: () => output.getBuffer(),
      async download(name: string) {
        downloads.push({ document, buffer: await output.getBuffer(), name })
      }
    }
  }
}
