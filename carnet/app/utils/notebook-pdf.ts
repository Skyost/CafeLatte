import displayFont from '@fontsource/dm-serif-text/files/dm-serif-text-latin-400-normal.woff?inline'

/** Load the notebook typography on demand for printable documents. */
export async function notebookPdf() {
  const [{ default: pdf }, { default: fonts }] = await Promise.all([
    import('pdfmake/build/pdfmake.min'), import('pdfmake/build/vfs_fonts')
  ])
  const fontFile = 'dm-serif-text.woff'
  pdf.addVirtualFileSystem({ ...fonts, [fontFile]: displayFont.split(',')[1]! })
  pdf.addFonts({ Display: { normal: fontFile } })
  return pdf
}
