import { computed, reactive, ref, type Ref } from 'vue'
import type { JournalBlock } from '#shared/journal-blocks'
import { commonLessonCategories, lessonCategoryKey } from '#shared/lesson-categories'
import { documentText, plainDocument, type LessonAttachment, type TextOp } from '#shared/lesson-document'
import type { ItemData } from '~/composables/useWorkspace'

/** An additional content of the lesson, keyed for the list and matched to its PRONOTE type. */
export type BlockRow = { key: string, block: JournalBlock, legacyKey?: string }

/** Fields of the first content, which the lesson stores at its top level. */
export type PrimaryFields = {
  primaryId: Ref<string | undefined>
  primaryCategory: Ref<string | undefined>
  lessonTitle: Ref<string>
  content: Ref<string>
  contentOps: Ref<TextOp[]>
  attachments: Ref<LessonAttachment[]>
}

/**
 * Contents of a lesson as edited in the form: the first content, the additional ones and the PRONOTE
 * type chosen for each. Types already observed in PRONOTE are drafted by their provider key, and types
 * of new contents are stored on the content itself.
 */
export function useLessonBlocks(original: Ref<Partial<ItemData>>, readOnly: Ref<boolean>, primary: PrimaryFields) {
  const { primaryId, primaryCategory, lessonTitle, content, contentOps, attachments } = primary
  /** Recreates the first text editor when its content is replaced from outside. */
  const editorVersion = ref(0)
  const observedCategories = computed(() => original.value.lessonCategories ?? [])
  const categoryDrafts = reactive(new Map(Object.entries(original.value.categoryDrafts || {})))
  const categoryOptions = computed(() => [...new Set<string>([
    ...(original.value.categoryOptions?.length ? original.value.categoryOptions : commonLessonCategories),
    ...observedCategories.value.map(b => b.name).filter(name => name !== 'Aucune')
  ])])
  const primaryBlock = reactive({ id: primaryId, title: lessonTitle, ops: contentOps, attachments, plannedCategory: primaryCategory })
  // Calendar imports can have a single combined body and several observed PRONOTE types.
  const combinedBody = computed(() => !original.value.nativeJournalRead && !original.value.additionalContents && !original.value.contentId && !original.value.plannedCategory)
  /** Match an older block without a provider ID to its observed type. */
  function legacyKey(block: JournalBlock, index: number) {
    if (block.id || block.plannedCategory || original.value.nativeJournalRead) return
    const category = observedCategories.value[index]
    if (category && (category.title === block.title || (combinedBody.value && index === 0))) return category.key
  }
  const primaryLegacyKey = ref(legacyKey(primaryBlock, 0))
  function blockRows(blocks: JournalBlock[], previous: BlockRow[] = []): BlockRow[] {
    return blocks.map((block, i) => {
      const row = previous[i]
      return {
        key: row && (!row.block.id || row.block.id === block.id) ? row.key : crypto.randomUUID(),
        block, legacyKey: legacyKey(block, i + 1)
      }
    })
  }
  const extraBlocks = ref(blockRows(original.value.additionalContents || []))
  /** Every content with the types offered for it, the first one included. */
  const contentRows = computed(() => [
    { key: 'primary', block: primaryBlock, legacyKey: primaryLegacyKey.value }, ...extraBlocks.value
  ].map((row, i) => {
    const key = row.block.id ? lessonCategoryKey(row.block.id) : row.legacyKey
    const combined = combinedBody.value && i === 0 && key === observedCategories.value[0]?.key && observedCategories.value.length > 1
    const keys = combined ? observedCategories.value.map(b => b.key) : [key]
    const categories = keys.map((categoryKey, j) => {
      const matches = categoryKey ? observedCategories.value.filter(b => b.key === categoryKey) : []
      const name = matches[0]?.name || ''
      const legacy = i === 0 && observedCategories.value.length <= 1 ? categoryDrafts.get('single') : undefined
      const selected = readOnly.value ? name : (categoryKey && categoryDrafts.get(categoryKey)) || row.block.plannedCategory || legacy || name
      const label = combined
        ? 'Type du contenu ' + (j + 1) + (matches[0]?.title ? ' · ' + matches[0].title : '')
        : extraBlocks.value.length ? 'Type du contenu ' + (i + 1) : 'Type de contenu'
      return { key: categoryKey, label, name, selected, ambiguous: matches.length > 1 }
    })
    return { ...row, categoryKey: key, categories }
  }))

  /** Store a type against its existing provider key or alongside a new block. */
  function setCategory(index: number, category: { key?: string, name: string }, value: string) {
    if ((index === 0 && observedCategories.value.length <= 1) || categoryDrafts.get('single') === value) categoryDrafts.delete('single')
    if (category.key) {
      if (!value || value === category.name) categoryDrafts.delete(category.key)
      else categoryDrafts.set(category.key, value)
    }
    else contentRows.value[index]!.block.plannedCategory = value || undefined
  }
  function setContent(text: string, ops: TextOp[]) {
    content.value = text
    contentOps.value = ops
  }
  function setBlockText(index: number, text: string, ops: TextOp[]) {
    if (index === 0) setContent(text, ops)
    else extraBlocks.value[index - 1]!.block.ops = ops
  }
  /** Make [block] the first content, whose fields the lesson stores at its top level. */
  function setPrimary(block: JournalBlock | undefined, legacy?: string) {
    primaryLegacyKey.value = legacy
    primaryId.value = block?.id
    primaryCategory.value = block?.plannedCategory
    lessonTitle.value = block?.title || ''
    setContent(block ? documentText(block.ops) : '', block?.ops ?? plainDocument(''))
    attachments.value = block?.attachments ?? []
    editorVersion.value++
  }
  function addBlock() {
    extraBlocks.value.push({ key: crypto.randomUUID(), block: { title: '', ops: plainDocument(''), attachments: [] } })
  }
  /** Promote the next block when the primary block is removed. */
  function removeBlock(index: number) {
    if (!extraBlocks.value.length) return
    const removed = contentRows.value[index]!
    if (removed.categoryKey) categoryDrafts.delete(removed.categoryKey)
    if (index > 0) {
      extraBlocks.value.splice(index - 1, 1)
      return
    }
    categoryDrafts.delete('single')
    const next = extraBlocks.value.shift()!
    setPrimary(next.block, next.legacyKey)
  }
  /** Whether the form has no content yet, so that a paste can fill it rather than add to it. */
  const empty = computed(() => !extraBlocks.value.length && !lessonTitle.value.trim() && !content.value.trim() && !attachments.value.length
    && !contentRows.value[0]!.categories.some(category => category.selected && category.selected !== 'Aucune'))
  /** Replace every content by pasted ones, keeping the PRONOTE identifiers of the existing contents. */
  function replaceBlocks(pasted: JournalBlock[]) {
    const previous = contentRows.value
    categoryDrafts.clear()
    const blocks = pasted.map((block, i) => {
      const prior = previous[i]
      if (!prior?.block.id) return block
      const category = prior.categories[0]!
      // An untyped copy gets a fresh unassigned block if the existing one has a type.
      if ((!block.plannedCategory || block.plannedCategory === 'Aucune') && category.name && category.name !== 'Aucune') return block
      if (category.key && block.plannedCategory && block.plannedCategory !== category.name)
        categoryDrafts.set(category.key, block.plannedCategory)
      return { ...block, id: prior.block.id, plannedCategory: undefined }
    })
    setPrimary(blocks.shift())
    extraBlocks.value = blocks.map(block => ({ key: crypto.randomUUID(), block }))
  }
  function appendBlocks(pasted: JournalBlock[]) {
    extraBlocks.value.push(...pasted.map(block => ({ key: crypto.randomUUID(), block })))
  }
  /** Read the contents again from a newer revision of the lesson. */
  function reload(data: Partial<ItemData>) {
    categoryDrafts.clear()
    for (const [key, name] of Object.entries(data.categoryDrafts ?? {})) categoryDrafts.set(key, name)
    primaryLegacyKey.value = legacyKey(primaryBlock, 0)
    extraBlocks.value = blockRows(data.additionalContents ?? [], extraBlocks.value)
  }
  /** Types and additional contents as kept in a recovered draft. */
  const draftFields = {
    primaryLegacyKey,
    categories: computed({
      get: () => Object.fromEntries(categoryDrafts),
      set: (values: Record<string, string>) => {
        categoryDrafts.clear()
        for (const [key, value] of Object.entries(values)) categoryDrafts.set(key, value)
      }
    }),
    blocks: computed({
      get: () => extraBlocks.value.map(entry => entry.block),
      set: (blocks: JournalBlock[]) => { extraBlocks.value = blockRows(blocks) }
    })
  }
  return {
    editorVersion, observedCategories, categoryDrafts, categoryOptions, extraBlocks, contentRows, empty, draftFields,
    setCategory, setBlockText, addBlock, removeBlock, replaceBlocks, appendBlocks, reload
  }
}
