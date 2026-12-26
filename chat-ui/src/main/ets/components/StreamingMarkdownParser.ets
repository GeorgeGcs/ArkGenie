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

export class StreamingMarkdownParser {
  private previous: string = '';
  private committed: MarkdownBlock[] = [];
  private tailStart: number = 0;
  private cached: MarkdownBlock[] = [];

  update(content: string): MarkdownBlock[] {
    const normalized = content.replace(/\r\n?/g, '\n');
    if (normalized === this.previous) { return this.cached; }
    if (!normalized.startsWith(this.previous)) {
      this.committed = [];
      this.tailStart = 0;
    }
    const tail = this.parse(normalized.substring(this.tailStart), this.tailStart);
    this.cached = this.committed.concat(tail);
    // 最后一行可能继续变成表格行，或让尚未换行的围栏失效。
    if (tail.length > 1) {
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
    this.previous = normalized;
    return this.cached;
  }

  private parse(content: string, base: number): MarkdownBlock[] {
    const result: MarkdownBlock[] = [];
    const lines: string[] = content.split('\n');
    let inCode = false;
    let codeLanguage = '';
    let codeLines: string[] = [];
    let paragraph: string[] = [];
    let offset = base;
    let paragraphStart = base;
    let codeStart = base;
    let fenceMarker = '';
    let fenceLength = 0;
    let fenceIndent = 0;

    const flushParagraph = (): void => {
      if (paragraph.length > 0) {
        result.push({ id: String(paragraphStart), offset: paragraphStart, kind: 'paragraph', text: paragraph.join('\n'), level: 0, language: '' });
        paragraph = [];
      }
    };
    const flushCode = (closed: boolean): void => {
      result.push({ id: String(codeStart), offset: codeStart, kind: 'code', text: codeLines.join('\n'),
        level: 0, language: codeLanguage, closed, end: Math.min(offset, base + content.length) });
      codeLines = [];
      codeLanguage = '';
    };

    for (let index = 0; index < lines.length; index++) {
      const line = lines[index];
      const lineStart = offset;
      offset += line.length + 1;
      const trimmed: string = line.trim();
      const fence = line.match(/^( {0,3})(`{3,}|~{3,})(.*)$/);
      if (inCode) {
        if (fence && fence[2][0] === fenceMarker && fence[2].length >= fenceLength && fence[3].trim().length === 0) {
          flushCode(true);
          inCode = false;
        } else {
          let remove = 0;
          while (remove < fenceIndent && line[remove] === ' ') { remove++; }
          codeLines.push(line.slice(remove));
        }
        continue;
      }
      if (fence && !(fence[2][0] === '`' && fence[3].indexOf('`') >= 0)) {
        flushParagraph();
        inCode = true;
        codeStart = lineStart;
        fenceMarker = fence[2][0];
        fenceLength = fence[2].length;
        fenceIndent = fence[1].length;
        codeLanguage = fence[3].trim().split(/\s+/)[0];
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
    if (inCode) {
      flushCode(false);
    } else {
      flushParagraph();
    }
    return result;
  }

}
