/**
 * Code spans and escapes adapted from markdown-it 14.1.0 (MIT).
 * Copyright (c) 2014 Vitaly Puzrin, Alex Kocharin.
 * https://github.com/markdown-it/markdown-it/tree/14.1.0/lib/rules_inline
 * Full license: src/main/resources/rawfile/third_party/markdown-it.LICENSE
 */

import { MarkdownEmphasis } from './MarkdownEmphasis';
import { autolink, MarkdownReferences, MarkdownTarget, readDestination, referenceKey, safeMarkdownLink } from './MarkdownLinks';

export interface MarkdownInline {
  text: string;
  bold: boolean;
  italic: boolean;
  code: boolean;
  href: string;
  strike?: boolean;
  image?: string;
  note?: string;
  anchor?: string;
  reference?: boolean;
  citation?: number;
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
  static plain(source: string): boolean {
    return !/[\\`\[*_~$<!]/.test(source);
  }

  static parse(source: string, refs?: MarkdownReferences): MarkdownInline[] {
    if (source.length > 131072 || MarkdownInlineParser.plain(source)) {
      return [MarkdownInlineParser.token(source, false, false, false, '')];
    }
    return MarkdownInlineParser.scan(source, '', 0, refs);
  }

  static safeLink(url: string): boolean {
    return safeMarkdownLink(url);
  }

  static allowImage(url: string, policy: (url: string) => boolean): boolean {
    if (!/^https:\/\/[^/?#@\s\\]+(?:[/?#]|$)/i.test(url) || !safeMarkdownLink(url)) { return false; }
    try { return policy(url) === true; } catch (_) { return false; }
  }

  // The rich library uses a blank ImageSpan when a proxy rejects the URL.
  // Use native alt text for affected segments while keeping permitted images inline.
  static needsAltText(source: string, policy: (url: string) => boolean): boolean {
    if (!source.includes('![')) { return false; }
    const labels = MarkdownInlineParser.linkLabels(source);
    for (const open of labels.keys()) {
      if (source[open - 1] !== '!') { continue; }
      const end = labels.get(open) as number;
      if (source[end + 1] === '(') {
        const target = readDestination(source, end + 2, true);
        if (!target || !MarkdownInlineParser.allowImage(target.url, policy)) { return true; }
      } else if (/\s/.test(source[end + 1] ?? '')) {
        // The enhanced parser also accepts spaces before an image destination.
        let pos = end + 1;
        while (pos < source.length && /\s/.test(source[pos])) { pos++; }
        if (source[pos] === '(') { return true; }
      }
    }
    return false;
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

  // Pair labels once so a stray "[" cannot absorb a later link or rescan its URL.
  private static linkLabels(source: string): Map<number, number> {
    const pairs: Map<number, number> = new Map();
    if (!source.includes(']')) { return pairs; }
    const open: number[] = [];
    const cache: BacktickCache = { scanned: false, positions: new Map<number, number>(), noCloseFrom: new Map<string, number>() };
    for (let pos = 0; pos < source.length; pos++) {
      if (source[pos] === '\\') { pos++; continue; }
      if (source[pos] === '`') {
        const code = MarkdownInlineParser.codeSpan(source, pos, cache);
        if (code) { pos = code.end - 1; }
        else { while (source[pos + 1] === '`') { pos++; } }
        continue;
      }
      if (source[pos] === '<') {
        const link = autolink(source, pos);
        if (link) { pos = link.end - 1; continue; }
      }
      if (source[pos] === '[') { open.push(pos); }
      if (source[pos] === ']' && open.length) {
        const start = open.pop() as number;
        pairs.set(start, pos);
      }
    }
    return pairs;
  }

  // Match both full and shortcut labels, including unresolved ones. Reuse
  // linkLabels so code spans and escaped brackets never enter the index.
  static referenceLabels(source: string): string[] {
    const result: string[] = [];
    if (source.length > 131072 || !source.includes('[')) { return result; }
    const pairs = MarkdownInlineParser.linkLabels(source);
    for (const open of pairs.keys()) {
      const end = pairs.get(open) as number;
      if (end - open > 1000) { continue; }
      const name = referenceKey(source.slice(open + 1, end));
      if (!name) { continue; }
      result.push('l' + name);
      if (name.startsWith('^')) { result.push('n' + name.slice(1).trim()); }
    }
    return result;
  }

  private static target(source: string, pos: number, end: number, labels: Map<number, number>,
    refs?: MarkdownReferences): MarkdownTarget | undefined {
    if (source[end + 1] === '(') { return readDestination(source, end + 2, true); }
    if (!refs?.links.size || end - pos > 1000) { return undefined; }
    const next = labels.get(end + 1);
    if (next === undefined && /^ref_[1-9]\d{0,3}$/.test(source.slice(pos + 1, end))) { return undefined; }
    if (next !== undefined && next - end > 1001) { return undefined; }
    const name = next === undefined || next === end + 2 ? source.slice(pos + 1, end) : source.slice(end + 2, next);
    const url = refs.links.get(referenceKey(name));
    return url === undefined ? undefined : { url, end: (next ?? end) + 1 };
  }

  private static scan(source: string, href: string, depth: number, refs?: MarkdownReferences): MarkdownInline[] {
    if (depth >= 16) { return [MarkdownInlineParser.token(source, false, false, false, href)]; }
    const result: MarkdownInline[] = [];
    const emphasis = new MarkdownEmphasis();
    const cache: BacktickCache = { scanned: false, positions: new Map<number, number>(), noCloseFrom: new Map<string, number>() };
    const labels = MarkdownInlineParser.linkLabels(source);
    let pending = '';
    const flush = (): void => {
      if (pending.length > 0) { result.push(MarkdownInlineParser.token(pending, false, false, false, href)); pending = ''; }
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
          flush(); result.push(MarkdownInlineParser.token(code.text, false, false, true, href)); pos = code.end; continue;
        }
        let end = pos + 1;
        while (source[end] === '`') { end++; }
        pending += source.slice(pos, end); pos = end; continue;
      }
      const ch = source[pos];
      if (!href && ch === '<') {
        const link = autolink(source, pos);
        if (link) {
          flush();
          result.push(MarkdownInlineParser.token(source.slice(pos + 1, link.end - 1), false, false, false, link.url));
          pos = link.end; continue;
        }
      }
      const image = ch === '!' && source[pos + 1] === '[';
      if (!href && (ch === '[' || image)) {
        const open = image ? pos + 1 : pos;
        const end = labels.get(open);
        if (end !== undefined) {
          const target = MarkdownInlineParser.target(source, open, end, labels, refs);
          if (target) {
            const title = source.slice(open + 1, end);
            const url = safeMarkdownLink(target.url) ? target.url : '';
            flush();
            const parts = MarkdownInlineParser.scan(title, url, depth + 1);
            if (image) {
              const alt = parts.map((span: MarkdownInline) => span.text).join('');
              const token = MarkdownInlineParser.token(alt || '图片', false, false, false, '');
              if (source[end + 1] !== '(') { token.reference = true; }
              if (/^https:\/\//i.test(url)) { token.image = url; }
              result.push(token);
            } else {
              if (source[end + 1] !== '(') { for (const part of parts) { part.reference = true; } }
              const anchor = refs?.outline.fragment(target.url);
              if (anchor) {
                for (const part of parts) { part.anchor = anchor; part.href = ''; }
              }
              result.push(...parts);
            }
            pos = target.end; continue;
          }
          if (!image && refs && end - open <= 1000 && source[end + 1] !== '(') {
            const label = source.slice(open + 1, end);
            const note = label.startsWith('^') ? referenceKey(label.slice(1)) : '';
            const citation = /^ref_[1-9]\d{0,3}$/.test(label) ? Number(label.slice(4)) : 0;
            if (note && (refs.notes.has(note) || (refs.awaitingNotes && refs.order.includes(note)))) {
              flush();
              const number = refs.order.indexOf(note);
              const token = MarkdownInlineParser.token('[' + (number < 0 ? label : String(number + 1)) + ']', false, false, false, '');
              if (refs.notes.has(note)) { token.note = note; }
              result.push(token);
              pos = end + 1; continue;
            }
            if (citation > 0 && citation <= refs.citations) {
              flush();
              const token = MarkdownInlineParser.token('[' + String(citation) + ']', false, false, false, '');
              token.citation = citation;
              result.push(token);
              pos = end + 1; continue;
            }
          }
        }
      }
      // Keep simple inline arithmetic legible without a TeX dependency.
      if (ch === '$' && source[pos - 1] !== '$' && source[pos + 1] !== '$') {
        const end = source.indexOf('$', pos + 1);
        if (end > pos && end - pos <= 257 && source[end + 1] !== '$') {
          const expression = source.slice(pos + 1, end);
          if (/^[a-zA-Z0-9 .()+*/^=×÷−-]+$/.test(expression) && /[=+*/^×÷−]/.test(expression) &&
            !/^\s|\s$/.test(expression) && /\d/.test(expression)) {
            flush();
            result.push(MarkdownInlineParser.token(expression, false, true, false, href));
            pos = end + 1;
            continue;
          }
        }
      }
      // ArkMark inlineInner, adapted to skip escapes and code spans inside the pair.
      if (ch === '~' && source[pos + 1] === '~' && source[pos - 1] !== '~' && source[pos + 2] !== '~') {
        const end = MarkdownInlineParser.closing(source, '~~', pos + 2, cache);
        if (end > pos + 2 && source[end + 2] !== '~' && !/\s/.test(source[pos + 2]) && !/\s/.test(source[end - 1])) {
          flush();
          const parts = MarkdownInlineParser.scan(source.slice(pos + 2, end), href, depth + 1, refs);
          for (const part of parts) { part.strike = true; result.push(part); }
          pos = end + 2; continue;
        }
      }
      if (ch === '*' || ch === '_') {
        const end = emphasis.scan(source, pos, result.length + (pending.length > 0 ? 1 : 0));
        if (end > pos) {
          flush();
          while (pos < end) {
            result.push(MarkdownInlineParser.token(ch, false, false, false, href));
            pos++;
          }
        } else {
          const start = pos++;
          while (source[pos] === ch) { pos++; }
          pending += source.slice(start, pos);
        }
        continue;
      }
      // markdown-it rules_inline/text.ts, restricted to our active rules.
      const run = pos++;
      while (pos < source.length && !/[\\`\[*_~$<!]/.test(source[pos])) { pos++; }
      pending += source.slice(run, pos);
    }
    flush();
    return emphasis.apply(result);
  }
}

/** A plain paragraph has one changing span. Inspect only the appended suffix. */
export class MarkdownSpanCache {
  private previous: string = '';
  private plain: boolean = true;
  private refs?: MarkdownReferences;
  private spans: MarkdownInline[] = [];
  private ids: WeakMap<MarkdownInline, number> = new WeakMap();
  private sequence: number = 0;

  update(text: string, refs?: MarkdownReferences): MarkdownInline[] {
    if (this.previous === text && refs === this.refs) { return this.spans; }
    const append = text.startsWith(this.previous);
    this.plain = append ? this.plain && MarkdownInlineParser.plain(text.slice(this.previous.length)) :
      MarkdownInlineParser.plain(text);
    const next: MarkdownInline[] = this.plain ?
      [{ text, bold: false, italic: false, code: false, href: '' }] : MarkdownInlineParser.parse(text, refs);
    for (let i = 0; !this.plain && i < next.length && i < this.spans.length; i++) {
      const old = this.spans[i];
      const part = next[i];
      if (old.text !== part.text || old.bold !== part.bold || old.italic !== part.italic || old.code !== part.code ||
        old.href !== part.href || old.strike !== part.strike || old.image !== part.image || old.note !== part.note ||
        old.reference !== part.reference || old.anchor !== part.anchor || old.citation !== part.citation) { break; }
      next[i] = old;
    }
    this.previous = text;
    this.refs = refs;
    this.spans = next;
    return next;
  }

  key(part: MarkdownInline): string {
    let id = this.ids.get(part);
    if (id === undefined) {
      id = ++this.sequence;
      this.ids.set(part, id);
    }
    return String(id);
  }
}
