/**
 * Fence rules adapted from markdown-it 14.1.0 (MIT).
 * Copyright (c) 2014 Vitaly Puzrin, Alex Kocharin.
 * https://github.com/markdown-it/markdown-it/blob/14.1.0/lib/rules_block/fence.mjs
 * Full license: src/main/resources/rawfile/third_party/markdown-it.LICENSE
 */

import { readDestination, referenceKey, safeMarkdownLink } from './MarkdownLinks';
import { MarkdownTable, MarkdownTableParser } from './MarkdownTable';

// ArkMark MarkdownParser.isThematicBreak / stripHeadingTail, Apache-2.0.
function thematicBreak(line: string): boolean {
  const marker = line[0];
  if (marker !== '-' && marker !== '*' && marker !== '_') { return false; }
  let count = 0;
  for (let i = 0; i < line.length; i++) {
    if (line[i] === marker) { count++; }
    else if (line[i] !== ' ' && line[i] !== '\t') { return false; }
  }
  return count >= 3;
}

function headingText(text: string): string {
  let end = text.length;
  while (end > 0 && text[end - 1] === '#') { end--; }
  if (end === 0) { return ''; }
  return end < text.length && /[ \t]/.test(text[end - 1]) ? text.slice(0, end).trimEnd() : text;
}

export interface MarkdownBlock {
  id: string;
  offset: number;
  kind: string;
  text: string;
  level: number;
  language: string;
  table?: MarkdownTable;
  checked?: boolean;
  closed?: boolean;
  confirmed?: boolean;
  end?: number;
  depth?: number;
  ordered?: boolean;
  label?: string;
}

export function codeFenceReady(block: MarkdownBlock, streaming: boolean): boolean {
  return block.closed === true && (!streaming || block.confirmed === true);
}

// markdown-it 的闭合标记检查可在任意字符处分片。最后一行没有换行时，
// 即使它暂时满足闭合条件，也保留扫描位置，下一片仍可能把它变回普通代码。
class CodeFence {
  private offset: number;
  private language: string;
  private marker: string;
  private length: number;
  private indent: number;
  private body: string = '';
  private lineStart: number = 0;
  private spaces: number = 0;
  private markers: number = 0;
  private trailing: boolean = false;
  private possible: boolean = true;
  complete: boolean = false;

  constructor(offset: number, language: string, marker: string, indent: number) {
    this.offset = offset;
    this.language = language;
    this.marker = marker[0];
    this.length = marker.length;
    this.indent = indent;
  }

  private line(part: string): void {
    let skip = 0;
    for (let i = 0; this.possible && i < part.length; i++) {
      const ch = part[i];
      if (this.markers === 0 && ch === ' ') {
        if (++this.spaces <= this.indent) { skip++; }
        if (this.spaces > 3) { this.possible = false; }
      } else if (!this.trailing && ch === this.marker) {
        this.markers++;
      } else if (this.markers >= this.length && ch.trim() === '' && ch !== '\u2028' && ch !== '\u2029') {
        this.trailing = true;
      } else {
        this.possible = false;
      }
    }
    this.body += part.slice(skip);
  }

  read(chunk: string): number {
    let start = 0;
    while (start < chunk.length) {
      const end = chunk.indexOf('\n', start);
      if (end < 0) {
        this.line(chunk.slice(start));
        return chunk.length;
      }
      this.line(chunk.slice(start, end));
      start = end + 1;
      if (this.possible && this.markers >= this.length) {
        this.complete = true;
        break;
      }
      this.body += '\n';
      this.lineStart = this.body.length;
      this.possible = true;
      this.spaces = 0;
      this.markers = 0;
      this.trailing = false;
    }
    return start;
  }

  block(end: number): MarkdownBlock {
    const closed = this.possible && this.markers >= this.length;
    const text = closed ? this.body.slice(0, Math.max(0, this.lineStart - 1)) : this.body;
    return { id: String(this.offset), offset: this.offset, kind: 'code', text, level: 0,
      language: this.language, closed, confirmed: this.complete, end };
  }
}

// Ant Design X useStreaming.ts, feedTableState (MIT). Freeze the shape only
// after the delimiter newline. Keep the unfinished row out of the shared rows.
interface TableState {
  offset: number;
  next: number;
  rows: string[][];
  align: string[];
}

export class StreamingMarkdownParser {
  private table?: TableState;
  private plain: boolean = false;
  private previous: string = '';
  private normalized: string = '';
  private fence?: CodeFence;
  private committed: MarkdownBlock[] = [];
  private tailStart: number = 0;
  private cached: MarkdownBlock[] = [];

  update(content: string): MarkdownBlock[] {
    if (content === this.previous) { return this.cached; }
    const append = content.startsWith(this.previous);
    if (!append) {
      this.committed = [];
      this.plain = false;
      this.table = undefined;
      this.tailStart = 0;
      this.fence = undefined;
      this.normalized = '';
    }
    let from = append ? this.previous.length : 0;
    if (append && this.previous.endsWith('\r') && content[from] === '\n') { from++; }
    const chunk = content.slice(from).replace(/\r\n?/g, '\n');
    this.previous = content;
    this.normalized += chunk;
    const normalized = this.normalized;
    // streaming-markdown parser_write/add_text: a plain run extends the last
    // text node. A newline can turn it into a setext heading or a table.
    if (this.plain && !chunk.includes('\n')) {
      const last = this.cached[this.cached.length - 1];
      const updated: MarkdownBlock = { id: last.id, offset: last.offset, kind: last.kind,
        text: last.text + chunk, level: 0, language: '' };
      this.cached = this.committed.concat(updated);
      return this.cached;
    }
    this.plain = false;
    if (this.fence) {
      this.tailStart += this.fence.read(chunk);
      const block = this.fence.block(this.tailStart);
      if (!this.fence.complete) {
        this.cached = this.committed.concat(block);
        return this.cached;
      }
      this.committed = this.committed.concat(block);
      this.fence = undefined;
    }
    const resume = this.table?.offset === this.tailStart ? this.table.next : this.tailStart;
    const tail = this.parse(normalized.substring(resume), resume);
    this.cached = this.committed.concat(tail);
    // 最后一行可能继续变成表格行，或让尚未换行的围栏失效。
    if (this.fence) {
      this.committed = this.cached.slice(0, -1);
      this.tailStart = normalized.length;
    } else if (tail.length > 1) {
      let keep = tail.length - 1;
      const previous = tail[keep - 1];
      const last = tail[keep];
      const lineEnd = normalized.indexOf('\n', last.offset);
      const openMarker = (last.kind === 'code' || last.kind === 'divider' || last.kind === 'list' || last.kind === 'definition') && lineEnd < 0;
      const openDelimiter = last.kind === 'table' && normalized.indexOf('\n', lineEnd + 1) < 0;
      if (previous.kind === 'table' || (previous.kind === 'paragraph' && (openMarker || openDelimiter))) { keep--; }
      this.committed = this.committed.concat(tail.slice(0, keep));
      this.tailStart = tail[keep].offset;
    }
    const last = this.cached[this.cached.length - 1];
    this.plain = last !== undefined && last.kind === 'paragraph' && this.tailStart === last.offset &&
      last.offset + last.text.length === normalized.length && !last.text.includes('\n') && /^\p{L}/u.test(last.text);
    if (this.table && this.table.offset !== this.tailStart) { this.table = undefined; }
    return this.cached;
  }

  private readTable(state: TableState, lines: string[], begin: number, result: MarkdownBlock[]): number {
    const width = state.align.length;
    const rows = state.rows.slice();
    let index = begin;
    let end = state.next;
    while (index < lines.length && (rows.length + 1) * width <= MarkdownTableParser.MAX_CELLS) {
      const row = lines[index].trim();
      if (!row.includes('|') || /^(?:`{3,}|~{3,}|>|#{1,6}\s|(?:[-*+]|\d+[.)])\s)/.test(row)) { break; }
      const cells = MarkdownTableParser.splitRowCells(row);
      if (cells.length === 0 || cells.length > width) { break; }
      while (cells.length < width) { cells.push(''); }
      rows.push(cells);
      end += lines[index++].length + 1;
      if (index < lines.length) {
        state.rows.push(cells);
        state.next = end;
      }
    }
    const data: MarkdownTable = { rows, align: state.align };
    result.push({ id: String(state.offset), offset: state.offset, kind: 'table',
      text: this.normalized.slice(state.offset, end).trimEnd(), table: data, level: 0, language: '' });
    if (index >= lines.length - 1 && state.next <= this.normalized.length) { this.table = state; }
    return index;
  }

  private parse(content: string, base: number): MarkdownBlock[] {
    const result: MarkdownBlock[] = [];
    const lines: string[] = content.split('\n');
    let fence: CodeFence | undefined = undefined;
    let paragraph: string[] = [];
    let offset = base;
    let paragraphStart = base;

    const flushParagraph = (): void => {
      if (paragraph.length > 0) {
        result.push({ id: String(paragraphStart), offset: paragraphStart, kind: 'paragraph', text: paragraph.join('\n'), level: 0, language: '' });
        paragraph = [];
      }
    };
    let begin = 0;
    const state = this.table;
    this.table = undefined;
    if (state && state.next === base) {
      begin = this.readTable(state, lines, 0, result);
      offset = state.next;
    }
    for (let index = begin; index < lines.length; index++) {
      const line = lines[index];
      const lineStart = offset;
      offset += line.length + 1;
      if (fence) {
        fence.read(index + 1 < lines.length ? line + '\n' : line);
        if (fence.complete) {
          result.push(fence.block(offset));
          fence = undefined;
        }
        continue;
      }
      const trimmed: string = line.trim();
      const open = line.match(/^( {0,3})(`{3,}|~{3,})(.*)$/);
      if (open && !(open[2][0] === '`' && open[3].indexOf('`') >= 0)) {
        flushParagraph();
        fence = new CodeFence(lineStart, open[3].trim().split(/\s+/)[0], open[2], open[1].length);
        if (index + 1 === lines.length) {
          result.push(fence.block(base + content.length));
          fence = undefined;
        }
        continue;
      }
      if (trimmed.length === 0) {
        flushParagraph();
        continue;
      }
      const headingMatch: RegExpMatchArray | null = trimmed.match(/^(#{1,6})\s+(.+)$/);
      if (headingMatch !== null) {
        flushParagraph();
        result.push({ id: String(lineStart), offset: lineStart, kind: 'heading',
          text: headingText(headingMatch[2]), level: headingMatch[1].length, language: '' });
        continue;
      }
      if (paragraph.length && /^ {0,3}(?:=+|-+)[ \t]*$/.test(line)) {
        result.push({ id: String(paragraphStart), offset: paragraphStart, kind: 'heading',
          text: paragraph.join('\n'), level: trimmed[0] === '=' ? 1 : 2, language: '' });
        paragraph = [];
        continue;
      }
      if (thematicBreak(trimmed)) {
        flushParagraph();
        result.push({ id: String(lineStart), offset: lineStart, kind: 'divider', text: '', level: 0, language: '' });
        continue;
      }
      // ArkMark collectFootnoteDef / collectBlockquote / collectList (Apache-2.0).
      const definition = line.match(/^ {0,3}\[([^\[\]]{1,999})\]:[ \t]*(.*)$/);
      if (definition) {
        const note = definition[1].startsWith('^');
        const label = referenceKey(definition[1].slice(note ? 1 : 0));
        const target = note ? undefined : readDestination(definition[2], 0, false);
        if (label && (note || (target && safeMarkdownLink(target.url)))) {
          flushParagraph();
          let value = target?.url ?? definition[2].trim();
          if (note) {
            while (index + 1 < lines.length && /^(?: {2}|\t)\s*\S/.test(lines[index + 1]) &&
              !/^ {0,3}(?:`{3,}|~{3,})/.test(lines[index + 1])) {
              offset += lines[++index].length + 1;
              value += '\n' + lines[index].trim();
            }
          }
          result.push({ id: String(lineStart), offset: lineStart, kind: note ? 'footnote' : 'definition',
            text: value, label, level: 0, language: '', end: Math.min(offset, this.normalized.length) });
          continue;
        }
      }
      if (trimmed.startsWith('>')) {
        flushParagraph();
        let inner = trimmed;
        let depth = 0;
        while (inner.startsWith('>') && depth < 6) {
          inner = inner.slice(1).trimStart();
          depth++;
        }
        result.push({ id: String(lineStart), offset: lineStart, kind: 'quote', text: inner, depth, level: 0, language: '' });
        continue;
      }
      const list = trimmed.match(/^(?:[-*+]|(\d+)[.)])\s+(.+)$/);
      if (list !== null) {
        flushParagraph();
        const checked = MarkdownTableParser.task(list[2]);
        const indent = line.slice(0, line.length - line.trimStart().length).replace(/\t/g, '    ').length;
        result.push({ id: String(lineStart), offset: lineStart, kind: 'list',
          text: checked === undefined ? list[2] : list[2].slice(3).trimStart(),
          level: Number(list[1] ?? 0), language: '', ordered: list[1] !== undefined, depth: Math.min(6, Math.floor(indent / 2)), checked });
        continue;
      }
      const table = MarkdownTableParser.header(trimmed, lines[index + 1] ?? '');
      if (table) {
        flushParagraph();
        offset += lines[++index].length + 1;
        const nextTable: TableState = { offset: lineStart, next: offset, rows: table.rows, align: table.align };
        index = this.readTable(nextTable, lines, index + 1, result) - 1;
        offset = nextTable.next;
        continue;
      }
      if (paragraph.length === 0) { paragraphStart = lineStart; }
      paragraph.push(line);
    }
    if (fence) {
      this.fence = fence;
      result.push(fence.block(base + content.length));
    } else {
      flushParagraph();
    }
    return result;
  }

}
