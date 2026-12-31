/**
 * Adapted from markdown-it 15.3.0, src/rules_inline/{state_inline,balance_pairs,emphasis}.ts.
 * Copyright (c) 2014 Vitaly Puzrin, Alex Kocharin. MIT, see third_party/markdown-it.LICENSE.
 * Each delimiter points to a native span. Matched delimiters become style changes.
 */
import type { MarkdownInline } from './MarkdownInlineParser';

interface Delimiter {
  marker: string;
  length: number;
  token: number;
  open: boolean;
  close: boolean;
  end: number;
}

function adjacent(text: string, pos: number): string {
  if (pos < 0 || pos >= text.length) { return ' '; }
  if (pos > 0 && (text.charCodeAt(pos) & 0xFC00) === 0xDC00) { pos--; }
  return String.fromCodePoint(text.codePointAt(pos) ?? 0xFFFD);
}

export class MarkdownEmphasis {
  private delimiters: Delimiter[] = [];

  scan(text: string, start: number, token: number): number {
    const marker = text[start];
    let end = start + 1;
    while (text[end] === marker) { end++; }
    const before = adjacent(text, start - 1);
    const after = adjacent(text, end);
    const punctuation = /[\p{P}\p{S}]/u;
    const prevPunct = punctuation.test(before);
    const nextPunct = punctuation.test(after);
    const prevSpace = /\s/.test(before);
    const nextSpace = /\s/.test(after);
    const left = !nextSpace && (!nextPunct || prevSpace || prevPunct);
    const right = !prevSpace && (!prevPunct || nextSpace || nextPunct);
    const open = left && (marker === '*' || !right || prevPunct);
    const close = right && (marker === '*' || !left || nextPunct);
    if ((!open && !close) || end - start + token > 2048) { return start; }
    for (let i = start; i < end; i++) {
      this.delimiters.push({ marker, length: end - start, token: token++, open, close, end: -1 });
    }
    return end;
  }

  private balance(): void {
    const items = this.delimiters;
    const stars = [-1, -1, -1, -1, -1, -1];
    const underscores = [-1, -1, -1, -1, -1, -1];
    let head = 0;
    let previous = -2;
    const jumps: number[] = [];
    for (let i = 0; i < items.length; i++) {
      const closer = items[i];
      jumps.push(0);
      if (items[head].marker !== closer.marker || previous !== closer.token - 1) { head = i; }
      previous = closer.token;
      if (!closer.close) { continue; }
      const bounds = closer.marker === '*' ? stars : underscores;
      const slot = (closer.open ? 3 : 0) + closer.length % 3;
      let lower = head - jumps[head] - 1;
      for (let j = lower; j > bounds[slot]; j -= jumps[j] + 1) {
        const opener = items[j];
        if (opener.marker !== closer.marker || !opener.open || opener.end >= 0) { continue; }
        if ((opener.close || closer.open) && (opener.length + closer.length) % 3 === 0 &&
          (opener.length % 3 !== 0 || closer.length % 3 !== 0)) { continue; }
        const skip = j > 0 && !items[j - 1].open ? jumps[j - 1] + 1 : 0;
        jumps[i] = i - j + skip;
        jumps[j] = skip;
        closer.open = false;
        opener.end = i;
        opener.close = false;
        lower = -1;
        previous = -2;
        break;
      }
      if (lower !== -1) { bounds[slot] = lower; }
    }
  }

  apply(tokens: MarkdownInline[]): MarkdownInline[] {
    const items = this.delimiters;
    if (!items.length) { return tokens; }
    this.balance();
    const styles: number[] = new Array<number>(tokens.length).fill(0);
    for (let i = items.length - 1; i >= 0; i--) {
      const start = items[i];
      if (start.end < 0) { continue; }
      const end = items[start.end];
      const outer = items[i - 1];
      const strong = i > 0 && outer.end === start.end + 1 && outer.marker === start.marker &&
        outer.token === start.token - 1 && items[outer.end].token === end.token + 1;
      styles[start.token] = strong ? 2 : 1;
      styles[end.token] = -styles[start.token];
      if (strong) {
        styles[outer.token] = 3;
        styles[items[outer.end].token] = 3;
        i--;
      }
    }
    let bold = 0;
    let italic = 0;
    const result: MarkdownInline[] = [];
    for (let idx = 0; idx < tokens.length; idx++) {
      const change = styles[idx];
      if (change !== 0) {
        if (Math.abs(change) === 2) { bold += change / 2; }
        else if (change !== 3) { italic += change; }
        continue;
      }
      const part = tokens[idx];
      part.bold = part.bold || bold > 0;
      part.italic = part.italic || italic > 0;
      const last = result[result.length - 1];
      if (last && !part.code && !last.code && !part.href && !last.href && !part.image && !last.image &&
        !last.note && !part.note && !last.citation && !part.citation &&
        !last.anchor && !part.anchor && !part.reference && !last.reference &&
        part.bold === last.bold && part.italic === last.italic && part.strike === last.strike) {
        last.text += part.text;
      } else { result.push(part); }
    }
    return result;
  }
}
