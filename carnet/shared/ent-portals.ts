/** An external portal that teachers can open to reach their PRONOTE space. */
export interface EntPortal {
  /** Stable option value, including the instance prefix for custom portals. */
  id: string
  /** Portal name shown to teachers. */
  name: string
  /** Public HTTPS address of the portal. */
  url: string
}

// Public entry points for schools that launch PRONOTE from their ENT application list.
const builtInPortals: EntPortal[] = [
  { id: 'atrium', name: 'Atrium · Provence-Alpes-Côte d’Azur', url: 'https://www.atrium-sud.fr/' },
  { id: 'colibri', name: 'Colibri · Martinique', url: 'https://colibri.ac-martinique.fr/' },
  { id: 'e-lyco', name: 'e-lyco · Pays de la Loire', url: 'https://ent.e-lyco.fr/' },
  { id: 'eclat', name: 'ÉCLAT-BFC · Bourgogne-Franche-Comté', url: 'https://www.eclat-bfc.fr/' },
  { id: 'normandie', name: 'L’Éduc de Normandie', url: 'https://ent.l-educdenormandie.fr/' },
  { id: 'aura', name: 'ENT Auvergne-Rhône-Alpes', url: 'https://www.ent.auvergnerhonealpes.fr/' },
  { id: 'hdf', name: 'ENT Hauts-de-France', url: 'https://connexion.enthdf.fr/' },
  { id: 'ent77', name: 'ENT77 · Seine-et-Marne', url: 'https://ent77.seine-et-marne.fr/' },
  { id: 'karukera', name: 'Karukera · Guadeloupe', url: 'https://karukera.ac-guadeloupe.fr/' },
  { id: 'leia', name: 'Leia · Corse', url: 'https://ent.leia.corsica/' },
  { id: 'lycee-connecte', name: 'Lycée Connecté · Nouvelle-Aquitaine', url: 'https://mon.lyceeconnecte.fr/' },
  { id: 'metice', name: 'Métice · La Réunion', url: 'https://metice.ac-reunion.fr/' },
  { id: 'mbn', name: 'Mon Bureau Numérique · Grand Est', url: 'https://www.monbureaunumerique.fr/' },
  { id: 'essonne', name: 'Mon collège · Essonne', url: 'https://moncollege.essonne.fr/ent/' },
  { id: 'occitanie', name: 'Mon ENT Occitanie', url: 'https://www.mon-ent-occitanie.fr/' },
  { id: 'monlycee', name: 'Monlycée.net · Île-de-France', url: 'https://psn.monlycee.net/' },
  { id: 'netocentre', name: 'NetO’Centre · Centre-Val de Loire', url: 'https://lycees.netocentre.fr/' },
  { id: 'paris', name: 'Paris Classe Numérique', url: 'https://ent.parisclassenumerique.fr/' },
  { id: 'toutatice', name: 'Toutatice · Bretagne', url: 'https://www.toutatice.fr/' },
  { id: 'wilapa', name: 'Wilapa · Guyane', url: 'https://wilapa-guyane.com/' }
]

/** Combine the built-in ENT catalogue with validated instance-specific HTTPS entry points. */
export function entPortals(config?: string) {
  if (!config?.trim()) {
    return builtInPortals
  }
  try {
    const custom: unknown = JSON.parse(config)
    if (!custom || typeof custom !== 'object' || Array.isArray(custom)) {
      throw Error()
    }
    const extra = Object.entries(custom).map(([name, address]) => {
      if (!name.trim() || typeof address !== 'string') {
        throw Error()
      }
      const url = new URL(address)
      if (url.protocol !== 'https:' || url.username || url.password || url.port || url.search || url.hash) {
        throw Error()
      }
      return { id: 'custom:' + name, name, url: url.href }
    })
    return [...builtInPortals, ...extra]
  }
  catch {
    throw Error('Vérifiez CAFELATTE_PRONOTE_ENT_PORTALS dans la configuration du serveur.')
  }
}

/** Resolve the selected ENT identifier, allowing an empty selection for automatic redirection. */
export function entPortal(id: unknown, config?: string) {
  if (id === undefined || id === '') {
    return undefined
  }
  const provider = entPortals(config).find(ent => ent.id === id)
  if (!provider) {
    throw new Error('Choisissez un ENT dans la liste ou utilisez la redirection automatique.')
  }
  return provider
}
