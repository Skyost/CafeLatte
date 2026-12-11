import assert from 'node:assert/strict'
import test from 'node:test'
import { entPortal, entPortals } from '../shared/ent-portals.ts'
import { isPronoteHost, teacherPortal } from '../shared/pronote-portal.ts'

test('les portails ENT sont des liens HTTPS distincts des serveurs de données PRONOTE', () => {
  const list = entPortals()
  assert.equal(new Set(list.map(p => p.id)).size, list.length)
  for (const { url } of list) {
    const { hostname, protocol } = new URL(url)
    assert.equal(protocol, 'https:')
    assert.equal(isPronoteHost(hostname), false)
  }
  assert.equal(entPortal('toutatice')?.url, 'https://www.toutatice.fr/')
  const config = JSON.stringify({ 'ENT local': 'https://ent.ecole.example/cas' })
  assert.equal(entPortal('custom:ENT local', config)?.url, 'https://ent.ecole.example/cas')
  assert.throws(() => entPortal('https://other.example'), /Choisissez/)
  assert.throws(() => entPortals('{"ENT":"http://other.example"}'), /configuration/)
})

test('les adresses PRONOTE des établissements sont normalisées pour le web, le téléphone et iCal', () => {
  const portal = 'https://0352318e.index-education.net/pronote/professeur.html'
  for (const value of ['0352318E', 'https://0352318e.index-education.net', portal.replace('/professeur.html', ''), portal.replace('professeur', 'mobile.professeur')]) {
    assert.equal(teacherPortal(value).href, portal)
  }
  assert.equal(isPronoteHost('pronote.0330000a.ac-bordeaux.fr'), true)
  assert.equal(isPronoteHost('portail.college-albertlougnon.ac-reunion.fr'), true)
  assert.equal(isPronoteHost('pronote.0330000a.ac-bordeaux.fr.other.example'), false)
  assert.equal(isPronoteHost('autre.exemple.fr', 'AUTRE.EXEMPLE.FR'), true)
  for (const suffix of ['eleve.html', 'parent.html', 'professeur.html?ticket=opaque']) {
    assert.throws(() => teacherPortal(portal.replace('professeur.html', suffix)))
  }
})
