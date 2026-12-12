/** Drafts belong to the current notebook, including on a shared classroom computer. */
export function entryDraftPrefix(account: string) {
  return 'cafe-latte.draft.v1:' + encodeURIComponent(account) + ':'
}

/** A draft can move to a newer baseline in memory even when browser storage is unavailable. */
export interface EntryDraftSnapshot {
  /** Stable ID of the edited item, including one allocated to an unsaved entry. */
  id: string
  /** Last persisted version seen by this editor, also carried across a journal refresh. */
  stored: string | null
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
  let version: string | null = null
  const changedElsewhere = ref(false)
  function apply(changes: Changes) {
    for (const [field, change] of Object.entries(changes)) {
      if (Object.hasOwn(form, field)) {
        Reflect.set(form, field, change.after ?? undefined)
      }
    }
  }
  try {
    version = transferred ? transferred.stored : localStorage.getItem(key)
    const stored = transferred ?? JSON.parse(version ?? 'null')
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
  // Two tabs may edit the same item ID. A tab may only replace the exact draft it last read or wrote.
  function write(next: string | null) {
    const current = localStorage.getItem(key)
    changedElsewhere.value = current !== version && current !== next
    if (changedElsewhere.value) {
      return false
    }
    if (current !== next) {
      if (next === null) {
        localStorage.removeItem(key)
      }
      else {
        localStorage.setItem(key, next)
      }
    }
    version = next
    return true
  }
  function flush() {
    if (finished || conflicting.value || !isCurrent()) {
      return
    }
    try {
      unavailable.value = !write(dirty.value ? JSON.stringify({ id, changes: changes.value }) : null)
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
      return write(null)
    }
    catch { return false }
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
    return { id, stored: version, changes: JSON.parse(JSON.stringify(conflicting.value ? pending : changes.value)) }
  }
  return { id, restored, unavailable, changedElsewhere, conflicting, dirty, resolve, finish, guard, snapshot, resetBaseline }
}
