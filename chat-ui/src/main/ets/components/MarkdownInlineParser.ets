/**
 * Code spans and escapes adapted from markdown-it 14.1.0 (MIT).
 * Copyright (c) 2014 Vitaly Puzrin, Alex Kocharin.
 * https://github.com/markdown-it/markdown-it/tree/14.1.0/lib/rules_inline
 * Full license: src/main/resources/rawfile/third_party/markdown-it.LICENSE
 */

export interface MarkdownInline {
  text: string;
  bold: boolean;
  italic: boolean;
  code: boolean;
  href: string;
}

interface CodeSpan {
  text: string;
  end: number;
}

interface BacktickCache {
  scanned: boolean;
  positions: Map<number, number>;
  noCloseFrom: Map<string, number>;
}

export class MarkdownInlineParser {
  static parse(source: string): MarkdownInline[] {
    if (source.length > 131072) { return [MarkdownInlineParser.token(source, false, false, false, '')]; }
    return MarkdownInlineParser.scan(source, false, false, '', 0);
  }

  static safeLink(url: string): boolean {
    return !/[\u0000-\u0020\u007f\\]/.test(url) && /^(https?:\/\/[^/?#]+(?:\/.*)?|mailto:[^@]+@[^@]+)$/i.test(url.split(/[?#]/)[0]);
  }

  private static token(text: string, bold: boolean, italic: boolean, code: boolean, href: string): MarkdownInline {
    return { text, bold, italic, code, href };
  }

  private static codeSpan(source: string, start: number, cache: BacktickCache): CodeSpan | undefined {
    let pos = start;
    while (source[pos] === '`') { pos++; }
    const openerLength = pos - start;
    if (cache.scanned && (cache.positions.get(openerLength) ?? 0) <= start) { return undefined; }
    let matchEnd = pos;
    let matchStart = source.indexOf('`', matchEnd);
    while (matchStart !== -1) {
      matchEnd = matchStart + 1;
      while (source[matchEnd] === '`') { matchEnd++; }
      if (matchEnd - matchStart === openerLength) {
        return { text: source.slice(pos, matchStart).replace(/\n/g, ' ').replace(/^ (.+) $/, '$1'), end: matchEnd };
      }
      cache.positions.set(matchEnd - matchStart, matchStart);
      matchStart = source.indexOf('`', matchEnd);
    }
    cache.scanned = true;
    return undefined;
  }

  private static closing(source: string, marker: string, start: number, cache: BacktickCache): number {
    const failedFrom = cache.noCloseFrom.get(marker);
    if (failedFrom !== undefined && start >= failedFrom) { return -1; }
    for (let pos = start; pos < source.length; pos++) {
      if (source[pos] === '\\') { pos++; continue; }
      if (source[pos] === '`') {
        const code = MarkdownInlineParser.codeSpan(source, pos, cache);
        if (code) { pos = code.end - 1; continue; }
      }
      if (source.startsWith(marker, pos)) { return pos; }
    }
    cache.noCloseFrom.set(marker, start);
    return -1;
  }

  private static scan(source: string, bold: boolean, italic: boolean, href: string, depth: number): MarkdownInline[] {
    if (depth >= 16) { return [MarkdownInlineParser.token(source, bold, italic, false, href)]; }
    const result: MarkdownInline[] = [];
    const cache: BacktickCache = { scanned: false, positions: new Map<number, number>(), noCloseFrom: new Map<string, number>() };
    let pending = '';
    const flush = (): void => {
      if (pending.length > 0) { result.push(MarkdownInlineParser.token(pending, bold, italic, false, href)); pending = ''; }
    };
    let pos = 0;
    while (pos < source.length) {
      if (result.length >= 2048) { pending += source.slice(pos); break; }
      if (source[pos] === '\\' && pos + 1 < source.length) {
        const next = source[pos + 1];
        if ('\\!"#$%&\'()*+,./:;<=>?@[]^_`{|}~-'.indexOf(next) >= 0) {
          pending += next; pos += 2; continue;
        }
      }
      if (source[pos] === '`') {
        const code = MarkdownInlineParser.codeSpan(source, pos, cache);
        if (code) {
          flush(); result.push(MarkdownInlineParser.token(code.text, bold, italic, true, href)); pos = code.end; continue;
        }
        let end = pos + 1;
        while (source[end] === '`') { end++; }
        pending += source.slice(pos, end); pos = end; continue;
      }
      if (source[pos] === '[' && href.length === 0) {
        const labelEnd = MarkdownInlineParser.closing(source, '](', pos + 1, cache);
        if (labelEnd !== -1) {
          let end = labelEnd + 2;
          let nesting = 1;
          while (end < source.length && nesting > 0 && nesting < 16) {
            if (source[end] === '\\') { end += 2; continue; }
            if (source[end] === '(') { nesting++; }
            if (source[end] === ')') { nesting--; }
            end++;
          }
          if (nesting === 0) {
            const url = source.slice(labelEnd + 2, end - 1);
            flush();
            result.push(...MarkdownInlineParser.scan(source.slice(pos + 1, labelEnd), bold, italic,
              MarkdownInlineParser.safeLink(url) ? url : '', depth + 1));
            pos = end; continue;
          }
        }
      }
      const ch = source[pos];
      if (ch === '*' || ch === '_') {
        const marker = source[pos + 1] === ch ? (source[pos + 2] === ch ? ch + ch + ch : ch + ch) : ch;
        const intraword = ch === '_' && pos > 0 && /[\p{L}\p{N}]/u.test(source[pos - 1]);
        const end = MarkdownInlineParser.closing(source, marker, pos + marker.length, cache);
        if (!intraword && end > pos + marker.length && !/\s/.test(source[pos + marker.length]) && !/\s/.test(source[end - 1])) {
          flush();
          result.push(...MarkdownInlineParser.scan(source.slice(pos + marker.length, end),
            bold || marker.length >= 2, italic || marker.length !== 2, href, depth + 1));
          pos = end + marker.length; continue;
        }
      }
      pending += source[pos++];
    }
    flush();
    return result;
  }
}
