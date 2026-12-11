/** Reserve the tab during the click, before the document is fetched or generated. */
export async function openDocumentTab(title: string, load: () => Promise<File | string>) {
  const tab = window.open('', '_blank')
  if (!tab) {
    throw new DOMException('Autorisez l’ouverture d’un nouvel onglet pour consulter le document.', 'NotAllowedError')
  }
  tab.opener = null
  const page = tab.document
  const viewport = page.createElement('meta')
  viewport.name = 'viewport'
  viewport.content = 'width=device-width, initial-scale=1'
  page.head.append(viewport)
  page.documentElement.lang = 'fr'
  page.documentElement.style.colorScheme = 'light dark'
  page.body.style.fontFamily = 'system-ui, sans-serif'
  page.title = title
  page.body.textContent = 'Ouverture du document…'
  let active = true
  tab.addEventListener('pagehide', () => {
    active = false
  }, { once: true })
  try {
    const document = await load()
    if (!active || tab.closed) {
      return
    }
    if (typeof document === 'string') {
      // Only validated web links are passed here. Do not send the notebook as a referrer.
      const link = page.createElement('a')
      link.href = document
      link.rel = 'noreferrer'
      link.click()
      return
    }
    // The tab owns the URL: closing the lesson does not interrupt the reader, and closing the tab releases it.
    const url = page.defaultView!.URL.createObjectURL(document)
    page.title = document.name
    if (document.type.startsWith('image/') || (document.type === 'application/pdf' && navigator.pdfViewerEnabled !== false)) {
      const viewer = page.createElement('iframe')
      viewer.title = document.name
      viewer.src = url
      viewer.style.cssText = 'position:fixed;inset:0;width:100%;height:100%;border:0'
      page.body.replaceChildren(viewer)
    }
    else {
      const message = page.createElement('p')
      message.textContent = 'Ce navigateur ne peut pas afficher ce document.'
      const link = page.createElement('a')
      link.href = url
      link.download = document.name
      link.textContent = 'Télécharger ' + document.name
      page.body.replaceChildren(message, link)
    }
  }
  catch (error) {
    if (active && !tab.closed) {
      tab.close()
    }
    throw error
  }
}
