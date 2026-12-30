/**
 * Fence rules adapted from markdown-it 14.1.0 (MIT).
 * Copyright (c) 2014 Vitaly Puzrin, Alex Kocharin.
 * https://github.com/markdown-it/markdown-it/blob/14.1.0/lib/rules_block/fence.mjs
 * Full license: src/main/resources/rawfile/third_party/markdown-it.LICENSE
 */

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
  end?: number;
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
      language: this.language, closed, end };
  }
}

export class StreamingMarkdownParser {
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
    const tail = this.parse(normalized.substring(this.tailStart), this.tailStart);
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
      const openMarker = (last.kind === 'code' || last.kind === 'divider' || last.kind === 'list') && lineEnd < 0;
      const openDelimiter = last.kind === 'table' && normalized.indexOf('\n', lineEnd + 1) < 0;
      if (previous.kind === 'table' || (previous.kind === 'paragraph' && (openMarker || openDelimiter))) { keep--; }
      this.committed = this.committed.concat(tail.slice(0, keep));
      this.tailStart = tail[keep].offset;
    }
    return this.cached;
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
    for (let index = 0; index < lines.length; index++) {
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
      const quoteMatch: RegExpMatchArray | null = trimmed.match(/^>\s?(.*)$/);
      if (quoteMatch !== null) {
        flushParagraph();
        result.push({ id: String(lineStart), offset: lineStart, kind: 'quote', text: quoteMatch[1], level: 0, language: '' });
        continue;
      }
      const list = trimmed.match(/^(?:[-*+]|(\d+)[.)])\s+(.+)$/);
      if (list !== null) {
        flushParagraph();
        const checked = MarkdownTableParser.task(list[2]);
        result.push({ id: String(lineStart), offset: lineStart, kind: 'list',
          text: checked === undefined ? list[2] : list[2].slice(3).trimStart(),
          level: Number(list[1] ?? 0), language: '', checked });
        continue;
      }
      const table = MarkdownTableParser.header(trimmed, lines[index + 1] ?? '');
      if (table) {
        flushParagraph();
        offset += lines[++index].length + 1;
        const width = table.align.length;
        while (index + 1 < lines.length && (table.rows.length + 1) * width <= MarkdownTableParser.MAX_CELLS) {
          const row = lines[index + 1].trim();
          if (!row.includes('|') || /^(?:`{3,}|~{3,}|>|#{1,6}\s|(?:[-*+]|\d+[.)])\s)/.test(row)) { break; }
          const cells = MarkdownTableParser.splitRowCells(row);
          if (cells.length === 0 || cells.length > width) { break; }
          while (cells.length < width) { cells.push(''); }
          table.rows.push(cells);
          offset += lines[++index].length + 1;
        }
        result.push({ id: String(lineStart), offset: lineStart, kind: 'table', text: content.slice(lineStart - base,
          offset - base).trimEnd(), table, level: 0, language: '' });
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
