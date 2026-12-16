import { parseDocument } from 'htmlparser2'

const hexColor = /^#[\da-f]{6}$/i

/** Normalize opaque HTML colors to the six hexadecimal digits used by both editors. */
export function lessonColor(value?: string) {
  const color = value?.trim().toLowerCase()
  if (!color) {
    return
  }
  if (hexColor.test(color)) {
    return color
  }
  if (/^#[\da-f]{3}$/.test(color)) {
    return color.replace(/[\da-f]/g, '$&$&')
  }
  const rgb = /^rgb\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$/.exec(color)
  if (rgb && rgb.slice(1).every(channel => Number(channel) <= 255)) {
    return '#' + rgb.slice(1).map(channel => Number(channel).toString(16).padStart(2, '0')).join('')
  }
}

/** Alignments supported by HTML paragraphs and the native editor. */
export const alignments = ['left', 'center', 'right', 'justify'] as const
export type LessonAlignment = typeof alignments[number]
/** Reject unknown CSS values at the HTML and storage boundaries. */
export function isAlignment(value: unknown): value is LessonAlignment {
  return alignments.some(item => item === value)
}

/** Formatting supported by the notebook's rich-text editors. */
type Marks = Partial<Record<'bold' | 'italic' | 'underline' | 'strike', true>> & {
  color?: string
  background?: string
  align?: LessonAlignment
  script?: 'sub' | 'super'
  list?: 'bullet' | 'ordered'
  header?: number
}
/** A text insertion and its optional inline or paragraph formatting. */
export interface TextOp {
  /** Text fragment, including any structural newlines. */
  insert: string
  /** Marks applied to this fragment. */
  attributes?: Marks
}
/** A labelled resource with exactly one source: URL, stored file or provider resource. */
export interface LessonAttachment {
  /** File name or descriptive label displayed to the teacher. */
  label: string
  /** External HTTP(S) resource. */
  url?: string
  /** SHA-256 identifier of a file uploaded to the notebook. */
  fileId?: string
  /** Resource label used to resolve an attachment through PRONOTE. */
  providerName?: string
  /** Selected PRONOTE catalogue identity, scoped to the lesson's linked establishment. */
  libraryId?: string
}
/** Accept absolute HTTP(S) links that do not contain credentials. */
export function webUrl(value: unknown): value is string {
  if (typeof value !== 'string' || value.length > 4096) {
    return false
  }
  try {
    const u = new URL(value)
    return ['http:', 'https:'].includes(u.protocol) && !!u.host && !u.username && !u.password
  }
  catch {
    return false
  }
}
/** Accept a bounded opaque provider identity without control characters. */
export const validLibraryId = (id: unknown): id is string =>
  typeof id === 'string' && id.length > 0 && id.length <= 256 && !/\s/.test(id) && [...id].every(c => c.charCodeAt(0) >= 32)

/** Validate attachment counts, labels and mutually exclusive source identifiers. */
export function validAttachments(value: unknown): value is LessonAttachment[] {
  return (
    Array.isArray(value)
    && value.length <= 100
    && value.every(
      a =>
        a
        && typeof a.label === 'string'
        && !!a.label.trim()
        && a.label.length <= 500
        && [a.url, a.fileId, a.providerName].filter(v => v !== undefined).length === 1
        && (a.libraryId === undefined || (validLibraryId(a.libraryId) && !a.fileId))
        && (a.url === undefined || webUrl(a.url))
        && (a.providerName === undefined
          || (typeof a.providerName === 'string' && a.providerName.length <= 500 && !!a.providerName.trim()))
        && (a.fileId === undefined || (typeof a.fileId === 'string' && /^[a-f0-9]{64}$/.test(a.fileId)))
    )
  )
}
/** Validate the allowed operations and required trailing newline of a rich-text document. */
export function validDocument(value: unknown): value is TextOp[] {
  return (
    Array.isArray(value)
    && value.length > 0
    && value.length <= 6000
    && value.every(
      op =>
        op
        && typeof op.insert === 'string'
        && !Object.keys(op).some(k => !['insert', 'attributes'].includes(k))
        && (op.attributes === undefined
          || (op.attributes
            && typeof op.attributes === 'object'
            && Object.entries(op.attributes).every(
              ([k, v]) =>
                (['bold', 'italic', 'underline', 'strike'].includes(k) && v === true)
                || ((k === 'color' || k === 'background') && typeof v === 'string' && hexColor.test(v))
                || (k === 'align' && isAlignment(v))
                || (k === 'script' && (v === 'sub' || v === 'super'))
                || (k === 'list' && ['ordered', 'bullet'].includes(String(v)))
                || (k === 'header' && [1, 2, 3].includes(v as number))
            )))
    )
    && value.at(-1).insert.endsWith('\n')
  )
}
/** Extract plain text without the editor's final structural newline. */
export function documentText(ops: TextOp[]) {
  return ops
    .map(op => op.insert)
    .join('')
    .replace(/\n$/, '')
}
/** Create editor operations from unformatted text. */
export function plainDocument(text: string): TextOp[] {
  return [{ insert: text + '\n' }]
}
/** Use formatted content when it matches the plain text, otherwise reconstruct it. */
export function documentFor(data: {
  content?: string
  contentOps?: TextOp[]
}) {
  return validDocument(data.contentOps) && documentText(data.contentOps) === (data.content || '')
    ? data.contentOps
    : plainDocument(data.content || '')
}

const paragraphTags = new Set(['div', 'p', 'li', 'h1', 'h2', 'h3'])

/** Editable text in the provider HTML, excluding generated line breaks and link labels. */
export interface FragmentText {
  /** UTF-16 offset in the editor's plain text, before merging adjacent operations. */
  offset: number
  /** Half-open range in the original HTML, including any encoded entities. */
  start: number
  end: number
  /** Decoded text before normalizing non-breaking spaces for the editor. */
  text: string
}

/** Convert provider markup to editor operations, optionally tracking the original text nodes. */
export function readFragment(html: string, source?: FragmentText[]) {
  const ops: TextOp[] = [],
    attachments: LessonAttachment[] = []
  const leading = source ? html.length - html.trimStart().length : 0
  let offset = 0
  function append(text: string, attrs: Marks = {}) {
    if (!text) {
      return
    }
    offset += text.length
    const attributes = Object.keys(attrs).length ? attrs : undefined
    const last = ops.at(-1)
    if (last && JSON.stringify(last.attributes) === JSON.stringify(attributes)) {
      last.insert += text
    }
    else {
      ops.push({ insert: text, ...(attributes && { attributes }) })
    }
  }
  function newline(attrs: Marks = {}, force = false) {
    if (force || (ops.length && !ops.at(-1)!.insert.endsWith('\n'))) {
      append('\n', attrs)
    }
  }
  type Node = ReturnType<typeof parseDocument>['children'][number]
  function separatesLines(node: Node | null) {
    return node?.type === 'tag' && (paragraphTags.has(node.name) || ['br', 'ul', 'ol'].includes(node.name))
  }
  function textOf(node: Node): string {
    return node.type === 'text' ? node.data : 'children' in node ? node.children.map(textOf).join('') : ''
  }
  function visit(node: Node, marks: Marks, list?: 'ordered' | 'bullet', align?: LessonAlignment) {
    if (node.type === 'text') {
      // Whitespace between block tags indents the HTML source. The tags already delimit the lines.
      if (/^[\t\n\f\r ]+$/.test(node.data) && (separatesLines(node.prev) || separatesLines(node.next))) {
        return
      }
      if (source && node.startIndex != null && node.endIndex != null) {
        source.push({ offset, start: leading + node.startIndex, end: leading + node.endIndex + 1, text: node.data })
      }
      append(node.data.replace(/\u00a0/g, ' '), marks)
      return
    }
    if (node.type !== 'tag' || ['style', 'script', 'iframe', 'object', 'template'].includes(node.name)) {
      return
    }
    const tag = node.name
    if (tag === 'a') {
      const label = textOf(node).trim().slice(0, 500),
        url = node.attribs.href?.trim()
      if (label && url && !/^javascript:|^data:|^file:/i.test(url)) {
        const attachment = webUrl(url) ? { label, url } : { label, providerName: label }
        if (!attachments.some(a => a.label === label && a.url === attachment.url)) {
          attachments.push(attachment)
        }
      }
      const siblings = node.parent && 'children' in node.parent ? node.parent.children : []
      if (siblings.some(other => other !== node && other.type === 'text' && other.data.trim())) {
        append(textOf(node), marks)
      }
      return
    }
    if (tag === 'br') {
      newline({ ...(list && { list }), ...(align && { align }) }, true)
      return
    }
    const block = paragraphTags.has(tag)
    if (block) {
      newline()
      if (isAlignment(node.attribs.align)) {
        align = node.attribs.align
      }
    }
    const attrs = { ...marks }
    const style = node.attribs.style || ''
    const color = tag === 'font' && lessonColor(node.attribs.color)
    if (color) {
      attrs.color = color
    }
    for (const declaration of style.split(';')) {
      const [property, value] = declaration.split(':').map(part => part.trim().toLowerCase())
      if (property === 'color' || property === 'background-color') {
        const shade = lessonColor(value)
        if (shade) {
          attrs[property === 'color' ? 'color' : 'background'] = shade
        }
      }
      if (property === 'text-align' && isAlignment(value)) {
        align = value
      }
    }
    if (['strong', 'b'].includes(tag) || /font-weight:\s*(?:bold|[6-9]00)/i.test(style)) {
      attrs.bold = true
    }
    if (['em', 'i'].includes(tag) || /font-style:\s*italic/i.test(style)) {
      attrs.italic = true
    }
    if (tag === 'u' || /text-decoration[^;]*underline/i.test(style)) {
      attrs.underline = true
    }
    if (['s', 'strike', 'del'].includes(tag) || /text-decoration[^;]*line-through/i.test(style)) {
      attrs.strike = true
    }
    if (tag === 'sup' || tag === 'sub') {
      attrs.script = tag === 'sup' ? 'super' : 'sub'
    }
    for (const child of node.children) {
      visit(child, attrs, tag === 'ol' ? 'ordered' : tag === 'ul' ? 'bullet' : list, align)
    }
    if (block) {
      // ProseMirror wraps list text in a paragraph. Its closing newline also
      // ends the item, so it must carry the list marker before </li> is read.
      const item = tag === 'li' || (list && node.parent?.type === 'tag' && node.parent.name === 'li')
      const line: Marks = item ? { list: list || 'bullet' } : /^h[123]$/.test(tag) ? { header: Number(tag[1]) } : {}
      if (align && align !== 'left') {
        line.align = align
      }
      newline(line)
    }
  }
  const document = parseDocument(html.trim(), source ? { withStartIndices: true, withEndIndices: true } : {})
  for (const child of document.children) {
    visit(child, {})
  }
  while (ops.length && !ops.at(-1)!.insert.trim() && !ops.at(-1)!.attributes) {
    ops.pop()
  }
  if (ops.length && !ops.at(-1)!.attributes) {
    ops.at(-1)!.insert = ops.at(-1)!.insert.trimEnd()
  }
  newline()
  if (!ops.length) {
    append('\n')
  }
  return { ops, attachments }
}

/** Encode literal text for an HTML text node, never an attribute or a tag. */
export function escapeDocumentText(text: string) {
  return text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')
}

/**
 * Serialize rich text for display or comparison. The compact layout is for
 * editors such as PRONOTE that render the browser's default block margins.
 * Keep the default markup stable for the notebook and sync comparisons.
 */
export function documentHtml(ops: TextOp[], layout: 'document' | 'compact' = 'document') {
  const html: string[] = []
  const compact = layout === 'compact'
  let line = '', list = ''
  function openBlock(tag: string, align?: LessonAlignment) {
    const style = [
      compact && tag !== 'div' && tag !== 'li' && 'margin: 0',
      isAlignment(align) && align !== 'left' && 'text-align: ' + align
    ].filter(Boolean).join('; ')
    return '<' + tag + (style ? ' style="' + style + '"' : '') + '>'
  }
  function finish(marks: Marks) {
    const next = marks.list === 'ordered' ? 'ol' : marks.list === 'bullet' ? 'ul' : ''
    if (next !== list) {
      if (list) {
        html.push('</' + list + '>')
      }
      if (next) {
        html.push(openBlock(next))
      }
      list = next
    }
    const tag = list ? 'li' : marks.header ? 'h' + marks.header : compact ? 'div' : 'p'
    html.push(openBlock(tag, marks.align) + (line || '<br>') + '</' + tag + '>')
    line = ''
  }
  for (const op of ops) {
    const marks = op.attributes || {}
    const parts = op.insert.split('\n')
    for (const [i, part] of parts.entries()) {
      let text = escapeDocumentText(part)
      if (text) {
        if (marks.script === 'super') {
          text = '<sup>' + text + '</sup>'
        }
        else if (marks.script === 'sub') {
          text = '<sub>' + text + '</sub>'
        }
        for (const [mark, tag] of [['bold', 'strong'], ['italic', 'em'], ['underline', 'u'], ['strike', 's']] as const) {
          if (marks[mark]) {
            text = '<' + tag + '>' + text + '</' + tag + '>'
          }
        }
        // Rebuild CSS from parsed values only, including for unvalidated local drafts.
        const color = lessonColor(marks.color), background = lessonColor(marks.background)
        if (color || background) {
          const style = [color && 'color: ' + color, background && 'background-color: ' + background].filter(Boolean).join('; ')
          text = '<span style="' + style + '">' + text + '</span>'
        }
        line += text
      }
      if (i < parts.length - 1) {
        finish(marks)
      }
    }
  }
  if (list) {
    html.push('</' + list + '>')
  }
  return html.join('')
}
