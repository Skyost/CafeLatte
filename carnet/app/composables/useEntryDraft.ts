/** Drafts belong to the current notebook, including on a shared classroom computer. */
export function entryDraftPrefix(account: string) {
  return 'cafe-latte.draft.v1:' + encodeURIComponent(account) + ':'
}

/** A draft can move to a newer baseline in memory even when browser storage is unavailable. */
export interface EntryDraftSnapshot {
  /** Stable ID of the edited item, including one allocated to an unsaved entry. */
  id: string
  /** Edited fields with their original baseline and draft values, used to detect overlapping edits. */
  changes: Record<string, { before: unknown, after: unknown }>
}

/**
 * Keep a field-level draft for the editor. Recovery can reapply an edit when
 * its baseline still matches and ask before overwriting a competing edit.
 *
 * @param key - Browser storage key scoped to the notebook and editor.
 * @param form - Reactive form from which the initial baseline is taken.
 * @param itemId - Existing item ID. A new editor receives a stable UUID.
 * @param isCurrent - Checks that the editor still belongs to the active notebook.
 * @param transferred - In-memory draft carried across an editor refresh.
 */
export function useEntryDraft<T extends Record<string, unknown>>(key: string, form: T, itemId: string | undefined, isCurrent: () => boolean, transferred?: EntryDraftSnapshot) {
  type Changes = EntryDraftSnapshot['changes']
  const baseline = shallowRef(JSON.parse(JSON.stringify(form)))
  const restored = ref(false), unavailable = ref(false), conflicting = ref(false)
  let pending: Changes = {}
  let id = itemId || crypto.randomUUID()
  let finished = false
  function apply(changes: Changes) {
    for (const [field, change] of Object.entries(changes)) {
      if (Object.hasOwn(form, field)) {
        Reflect.set(form, field, change.after ?? undefined)
      }
    }
  }
  try {
    const stored = transferred ?? JSON.parse(localStorage.getItem(key) ?? 'null')
    if (stored && typeof stored.id === 'string' && (!itemId || stored.id === itemId) && stored.changes) {
      id = stored.id
      pending = stored.changes
      conflicting.value = Object.entries(pending).some(([field, { before, after }]) =>
        JSON.stringify(baseline.value[field]) !== JSON.stringify(before) && JSON.stringify(baseline.value[field]) !== JSON.stringify(after))
      if (!conflicting.value) {
        apply(pending)
      }
      restored.value = true
    }
  }
  catch { unavailable.value = true }
  const changes = computed(() => Object.fromEntries(Object.entries(form)
    .filter(([field, value]) => JSON.stringify(baseline.value[field]) !== JSON.stringify(value))
    .map(([field, value]) => [field, { before: baseline.value[field], after: value }])))
  /** Treat the clean fields just received from the server as the basis for future edits. */
  function resetBaseline() {
    baseline.value = JSON.parse(JSON.stringify(form))
    restored.value = false
  }
  const dirty = computed(() => conflicting.value || Object.keys(changes.value).length > 0)
  function clearStored() {
    const previous = localStorage.getItem(key)
    if (previous && JSON.parse(previous).id === id) {
      localStorage.removeItem(key)
    }
  }
  function flush() {
    if (finished || conflicting.value || !isCurrent()) {
      return
    }
    try {
      if (dirty.value) {
        localStorage.setItem(key, JSON.stringify({ id, changes: changes.value }))
      }
      else {
        clearStored()
      }
      unavailable.value = false
    }
    catch { unavailable.value = true }
  }
  watch(changes, flush, { deep: true })
  function resolve(useDraft: boolean) {
    if (useDraft) {
      apply(pending)
    }
    conflicting.value = false
    restored.value = useDraft
    flush()
  }
  function finish() {
    finished = true
    try {
      clearStored()
    }
    catch { unavailable.value = true }
  }
  const { ask } = useAsk()
  async function guard() {
    if (finished || !isCurrent() || !dirty.value) {
      return true
    }
    flush()
    return ask(unavailable.value
      ? { title: 'Quitter sans enregistrer ?', message: 'Le navigateur ne peut pas conserver ce brouillon. Vos modifications seront perdues.', confirm: 'Quitter', cancel: 'Continuer la saisie', danger: true }
      : { title: 'Quitter la fiche ?', message: 'Vos modifications resteront en brouillon sur cet appareil. Vous les retrouverez en rouvrant la fiche.', confirm: 'Quitter', cancel: 'Continuer la saisie' })
  }
  function beforeUnload(event: BeforeUnloadEvent) {
    flush()
    if (dirty.value && unavailable.value && !finished) {
      event.preventDefault()
    }
  }
  onMounted(() => window.addEventListener('beforeunload', beforeUnload))
  onBeforeUnmount(() => {
    window.removeEventListener('beforeunload', beforeUnload)
    flush()
  })
  onBeforeRouteUpdate(guard)
  onBeforeRouteLeave(guard)
  function snapshot(): EntryDraftSnapshot {
    return { id, changes: JSON.parse(JSON.stringify(conflicting.value ? pending : changes.value)) }
  }
  return { id, restored, unavailable, conflicting, dirty, resolve, finish, guard, snapshot, resetBaseline }
}
