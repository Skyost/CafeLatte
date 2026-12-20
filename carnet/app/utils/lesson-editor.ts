import { palette } from '@cafe-latte/shared/palette'
import { baseKeymap, chainCommands, toggleMark } from 'prosemirror-commands'
import { history, redo, redoDepth, undo, undoDepth } from 'prosemirror-history'
import { keymap } from 'prosemirror-keymap'
import { Schema, type Mark, type MarkSpec, type Node as DocNode } from 'prosemirror-model'
import { bulletList, liftListItem, listItem, orderedList, splitListItem, wrapInList } from 'prosemirror-schema-list'
import { EditorState, TextSelection, type Command } from 'prosemirror-state'
import { EditorView, type MarkViewConstructor } from 'prosemirror-view'
import { isAlignment, lessonColor, type LessonAlignment, type TextOp } from '../../shared/lesson-document.ts'

export type LessonPaint = 'color' | 'background'
const paintKeys = ['background', 'color'] as const

/** Keep text and highlighting independent so either can change without erasing the other. */
function paintMark(property: 'color' | 'background-color'): MarkSpec {
  function parse(value: string) {
    const shade = lessonColor(value)
    return shade ? { shade } : false
  }
  return {
    attrs: { shade: {} },
    parseDOM: [
      { style: property, getAttrs: parse },
      ...(property === 'color' ? [{ tag: 'font[color]', getAttrs: (element: HTMLElement) => parse(element.getAttribute('color')!) }] : [])
    ],
    toDOM: mark => ['span', { style: property + ': ' + mark.attrs.shade }, 0]
  }
}

// The preview can adapt to dark mode without changing the HTML copied to other apps.
function paintView(key: LessonPaint): MarkViewConstructor {
  return (mark) => {
    const dom = document.createElement('span')
    dom.className = 'lesson-' + key
    dom.style.setProperty('--shade', mark.attrs.shade)
    if (key === 'background') {
      const channel = (i: number) => Number.parseInt(mark.attrs.shade.slice(i, i + 2), 16)
      const brightness = 0.299 * channel(1) + 0.587 * channel(3) + 0.114 * channel(5)
      dom.style.color = brightness < 138 ? palette.light.page : palette.light.espresso
    }
    return { dom }
  }
}

const alignment = { default: 'left' }
function blockAttrs(element: HTMLElement) {
  const align = element.style.textAlign || element.getAttribute('align') || element.closest('li')?.style.textAlign
  return { align: isAlignment(align) ? align : 'left' }
}
function blockStyle(node: DocNode) {
  return node.attrs.align === 'left' ? {} : { style: 'text-align: ' + node.attrs.align }
}

/** Only expose HTML structures that the notebook can store. */
const schema = new Schema({
  nodes: {
    doc: { content: 'block+' },
    paragraph: {
      group: 'block', content: 'inline*', attrs: { align: alignment },
      parseDOM: [{ tag: 'p', getAttrs: blockAttrs }, { tag: 'div', getAttrs: blockAttrs }],
      toDOM: node => ['p', blockStyle(node), 0]
    },
    heading: {
      group: 'block', content: 'inline*', attrs: { level: { default: 2 }, align: alignment },
      parseDOM: [1, 2, 3].map(level => ({ tag: 'h' + level, getAttrs: (element: HTMLElement) => ({ level, ...blockAttrs(element) }) })),
      toDOM: node => ['h' + node.attrs.level, blockStyle(node), 0]
    },
    bullet: { ...bulletList, group: 'block', content: 'item+' },
    ordered: { ...orderedList, group: 'block', content: 'item+' },
    item: { ...listItem, content: 'paragraph+' },
    text: { group: 'inline' },
    break: { inline: true, group: 'inline', parseDOM: [{ tag: 'br' }], toDOM: () => ['br'] }
  },
  marks: {
    background: paintMark('background-color'),
    color: paintMark('color'),
    bold: {
      parseDOM: [
        { tag: 'strong' }, { tag: 'b' },
        { style: 'font-weight', getAttrs: value => /^(bold|[6-9]00)$/.test(value) ? null : false }
      ],
      toDOM: () => ['strong', 0]
    },
    italic: { parseDOM: [{ tag: 'em' }, { tag: 'i' }, { style: 'font-style=italic' }], toDOM: () => ['em', 0] },
    underline: { parseDOM: [{ tag: 'u' }, { style: 'text-decoration=underline' }], toDOM: () => ['u', 0] },
    strike: {
      parseDOM: [{ tag: 's' }, { tag: 'del' }, { tag: 'strike' }, { style: 'text-decoration=line-through' }],
      toDOM: () => ['s', 0]
    },
    super: { excludes: 'sub', parseDOM: [{ tag: 'sup' }], toDOM: () => ['sup', 0] },
    sub: { excludes: 'super', parseDOM: [{ tag: 'sub' }], toDOM: () => ['sub', 0] }
  }
})
const { nodes, marks } = schema
const inline = ['bold', 'italic', 'underline', 'strike'] as const

/** Build the editor tree without reparsing HTML or trimming spaces from unfinished drafts. */
export function lessonDoc(ops: TextOp[]) {
  const blocks: DocNode[] = []
  let line: DocNode[] = []
  let listType: 'ordered' | 'bullet' | undefined
  let items: DocNode[] = []
  function flushList() {
    if (listType) {
      blocks.push(nodes[listType].create(null, items))
      items = []
      listType = undefined
    }
  }
  for (const { insert, attributes } of ops) {
    const styles: Mark[] = []
    for (const key of inline) {
      if (attributes?.[key]) {
        styles.push(marks[key].create())
      }
    }
    for (const key of paintKeys) {
      const shade = lessonColor(attributes?.[key])
      if (shade) {
        styles.push(marks[key].create({ shade }))
      }
    }
    if (attributes?.script) {
      styles.push(marks[attributes.script].create())
    }
    for (const [index, text] of insert.split('\n').entries()) {
      if (index) {
        const { list, header, align } = attributes ?? {}
        if (list !== listType) {
          flushList()
        }
        if (list) {
          listType = list
          items.push(nodes.item.create(null, nodes.paragraph.create({ align }, line)))
        }
        else {
          blocks.push(header ? nodes.heading.create({ level: header, align }, line) : nodes.paragraph.create({ align }, line))
        }
        line = []
      }
      if (text) {
        line.push(schema.text(text, styles))
      }
    }
  }
  flushList()
  if (line.length || !blocks.length) {
    blocks.push(nodes.paragraph.create(null, line))
  }
  return nodes.doc.create(null, blocks)
}

/** Stored documents keep paragraph attributes on the newline that terminates each line. */
export function lessonOps(doc: DocNode) {
  const ops: TextOp[] = []
  function append(insert: string, attributes?: TextOp['attributes']) {
    const previous = ops.at(-1)
    if (previous && !previous.attributes && !attributes) {
      previous.insert += insert
    }
    else {
      ops.push(attributes ? { insert, attributes } : { insert })
    }
  }
  function write(block: DocNode, format?: TextOp['attributes']) {
    if (block.attrs.align !== 'left') {
      format = { ...format, align: block.attrs.align }
    }
    block.forEach((child) => {
      if (child.type === nodes.break) {
        append('\n', format)
        return
      }
      const attrs: NonNullable<TextOp['attributes']> = {}
      for (const key of inline) {
        if (marks[key].isInSet(child.marks)) {
          attrs[key] = true
        }
      }
      for (const key of paintKeys) {
        const paint = marks[key].isInSet(child.marks)
        if (paint) {
          attrs[key] = paint.attrs.shade
        }
      }
      if (marks.super.isInSet(child.marks)) {
        attrs.script = 'super'
      }
      if (marks.sub.isInSet(child.marks)) {
        attrs.script = 'sub'
      }
      append(child.text!, child.marks.length ? attrs : undefined)
    })
    append('\n', format)
  }
  doc.forEach((block) => {
    if (block.type === nodes.bullet || block.type === nodes.ordered) {
      const list = block.type === nodes.bullet ? 'bullet' : 'ordered'
      block.forEach(item => item.forEach(paragraph => write(paragraph, { list })))
    }
    else {
      write(block, block.type === nodes.heading ? { header: block.attrs.level } : undefined)
    }
  })
  return ops
}

/** The flat notebook format only allows paragraphs inside list items. */
function currentList({ selection: { $from } }: EditorState) {
  return $from.depth >= 3 ? $from.node(-2).type : undefined
}

/** Toggle a list or change its numbering without nesting one list inside another. */
function listCommand(kind: 'ordered' | 'bullet'): Command {
  return (state, dispatch) => {
    const current = currentList(state)
    if (!current) {
      return wrapInList(nodes[kind])(state, dispatch)
    }
    if (current === nodes[kind]) {
      return liftListItem(nodes.item)(state, dispatch)
    }
    dispatch?.(state.tr.setNodeMarkup(state.selection.$from.before(-2), nodes[kind]).scrollIntoView())
    return true
  }
}

const commands = {
  bold: toggleMark(marks.bold),
  italic: toggleMark(marks.italic),
  underline: toggleMark(marks.underline),
  strike: toggleMark(marks.strike),
  super: toggleMark(marks.super),
  sub: toggleMark(marks.sub),
  bullet: listCommand('bullet'),
  ordered: listCommand('ordered')
} satisfies Record<string, Command>
type Toggle = keyof typeof commands
export type LessonFormat = Toggle | 'undo' | 'redo' | 'clear'
  | { paint: LessonPaint, shade?: string } | { align: LessonAlignment } | { level: number }

/** Change all selected paragraphs in one undo step, preserving each block's other attributes. */
function formatCommand(format: LessonFormat): Command {
  if (typeof format === 'string' && format !== 'clear') {
    return format === 'undo' ? undo : format === 'redo' ? redo : commands[format]
  }
  return (state, dispatch) => {
    const { from, to, empty } = state.selection
    const tr = state.tr
    if (format === 'clear') {
      if (empty) {
        tr.setStoredMarks([])
      }
      else {
        tr.removeMark(from, to)
      }
    }
    else if ('paint' in format) {
      const mark = marks[format.paint]
      const shade = lessonColor(format.shade)
      if (empty) {
        tr.removeStoredMark(mark)
        if (shade) {
          tr.addStoredMark(mark.create({ shade }))
        }
      }
      else {
        tr.removeMark(from, to, mark)
        if (shade) {
          tr.addMark(from, to, mark.create({ shade }))
        }
      }
    }
    else {
      state.doc.nodesBetween(from, to, (node, pos, parent) => {
        if (!node.isTextblock) {
          return
        }
        if ('align' in format) {
          tr.setNodeMarkup(pos, undefined, { ...node.attrs, align: format.align })
        }
        else if (parent?.type === nodes.doc) {
          tr.setNodeMarkup(pos, format.level ? nodes.heading : nodes.paragraph, { level: format.level, align: node.attrs.align })
        }
      })
    }
    dispatch?.(tr.scrollIntoView())
    return true
  }
}

/** Read the caret's pending marks and the selection without making the editor reactive. */
function toolbarState(state: EditorState) {
  const { $from, from, to, empty } = state.selection
  const atStart = empty ? state.storedMarks || $from.marks() : $from.nodeAfter?.marks || []
  const active = (Object.keys(commands) as Toggle[]).filter((format) => {
    if (format === 'bullet' || format === 'ordered') {
      return currentList(state) === nodes[format]
    }
    return empty ? !!marks[format].isInSet(atStart) : state.doc.rangeHasMark(from, to, marks[format])
  })
  function shade(key: LessonPaint): string | undefined {
    return marks[key].isInSet(atStart)?.attrs.shade
  }
  return {
    active,
    level: Number($from.parent.attrs.level || 0),
    align: $from.parent.attrs.align as LessonAlignment,
    inList: !!currentList(state),
    color: shade('color'),
    background: shade('background'),
    canUndo: undoDepth(state) > 0,
    canRedo: redoDepth(state) > 0
  }
}
export type LessonToolbar = ReturnType<typeof toolbarState>

const bindings = keymap({
  'Mod-b': commands.bold, 'Mod-i': commands.italic, 'Mod-u': commands.underline,
  'Mod-z': undo, 'Mod-y': redo, 'Mod-Shift-z': redo,
  'Mod-Shift-7': commands.ordered, 'Mod-Shift-8': commands.bullet,
  'Enter': chainCommands(splitListItem(nodes.item), liftListItem(nodes.item))
})

/** Mount one independent editor. Programmatic refreshes never emit a user edit. */
export function mountLessonEditor(
  host: HTMLElement,
  initial: TextOp[],
  options: { label: string, readOnly?: boolean },
  changed: (ops: TextOp[]) => void,
  selected: (state: LessonToolbar) => void
) {
  const plugins = [history(), bindings, keymap(baseKeymap)]
  const attributes = () => ({
    'role': 'textbox', 'aria-label': options.label, 'aria-readonly': String(!!options.readOnly), 'aria-multiline': 'true'
  })
  const view = new EditorView(host, {
    state: EditorState.create({ doc: lessonDoc(initial), plugins }),
    attributes,
    markViews: { color: paintView('color'), background: paintView('background') },
    handlePaste(editor, _event, slice) {
      // ProseMirror normally merges the first pasted text block into the current paragraph.
      // An empty destination should keep the heading or alignment of that first block.
      const { selection: { empty, $from }, tr } = editor.state
      const first = slice.content.firstChild
      if (!empty || $from.depth !== 1 || $from.parent.content.size || $from.parent.type !== nodes.paragraph
        || !first?.isTextblock || (first.type !== nodes.heading && first.attrs.align === 'left')) {
        return false
      }
      const start = $from.before()
      tr.replaceWith(start, $from.after(), slice.content)
      tr.setSelection(TextSelection.near(tr.doc.resolve(start + slice.content.size), -1))
      editor.dispatch(tr.scrollIntoView().setMeta('paste', true).setMeta('uiEvent', 'paste'))
      return true
    },
    editable: () => !options.readOnly,
    dispatchTransaction(transaction) {
      const state = view.state.apply(transaction)
      view.updateState(state)
      selected(toolbarState(state))
      if (transaction.docChanged) {
        changed(lessonOps(state.doc))
      }
    }
  })
  selected(toolbarState(view.state))
  return {
    format(kind: LessonFormat) {
      if (!options.readOnly) {
        formatCommand(kind)(view.state, view.dispatch)
        view.focus()
      }
    },
    refresh(ops: TextOp[]) {
      const doc = lessonDoc(ops)
      if (doc.eq(view.state.doc)) {
        return
      }
      const { anchor, head } = view.state.selection
      const position = (offset: number) => doc.resolve(Math.min(offset, doc.content.size))
      const selection = TextSelection.between(position(anchor), position(head))
      view.updateState(EditorState.create({ doc, selection, plugins }))
      selected(toolbarState(view.state))
    },
    updateOptions: () => view.setProps({ attributes, editable: () => !options.readOnly }),
    destroy: () => view.destroy()
  }
}
