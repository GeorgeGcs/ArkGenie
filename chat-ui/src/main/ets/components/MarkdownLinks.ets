import { MarkdownNavigation, MarkdownOutline } from './MarkdownOutline';

/**
 * Link destinations, titles, references and autolinks adapted from markdown-it 15.3.0 (MIT).
 * Copyright (c) 2014 Vitaly Puzrin, Alex Kocharin. See third_party/markdown-it.LICENSE.
 */
export interface MarkdownTarget {
  url: string;
  end: number;
}

export function referenceKey(label: string): string {
  return label.trim().replace(/[ \t\n\r]+/g, ' ').toLowerCase().toUpperCase();
}

export function safeMarkdownLink(url: string): boolean {
  return url.length <= 8192 && !/[\u0000-\u0020\u007f\\<>]/.test(url) &&
    /^(https?:\/\/[^/?#]+(?:\/.*)?|mailto:[^@]+@[^@]+)$/i.test(url.split(/[?#]/)[0]);
}

function skipSpace(source: string, pos: number, limit: number): number {
  while (pos < limit && /[ \t\r\n]/.test(source[pos])) { pos++; }
  return pos;
}

export function readDestination(source: string, start: number, inline: boolean): MarkdownTarget | undefined {
  const limit = Math.min(start + 8193, source.length);
  const first = skipSpace(source, start, limit);
  let pos = first;
  const angle = source[first] === '<';
  if (angle) { pos++; }
  let level = 0;
  while (pos < limit) {
    const ch = source[pos];
    if (ch === '\\' && /[!-/:-@[-`{-~]/.test(source[pos + 1])) { pos += 2; continue; }
    if (angle) {
      if (ch === '\n' || ch === '<') { return undefined; }
      if (ch === '>') { break; }
    } else {
      if (/[\s\u0000-\u001f\u007f]/.test(ch)) { break; }
      if (ch === '(' && ++level >= 16) { return undefined; }
      if (ch === ')') {
        if (!level) { break; }
        level--;
      }
    }
    pos++;
  }
  if (level || (angle && source[pos] !== '>') || (!inline && first === pos)) { return undefined; }
  const url = source.slice(first + (angle ? 1 : 0), pos).replace(/\\([!-/:-@[-`{-~])/g, '$1');
  if (angle) { pos++; }
  const next = skipSpace(source, pos, limit);
  if (next !== pos && (source[next] === '"' || source[next] === "'" || source[next] === '(')) {
    const closing = source[next] === '(' ? ')' : source[next];
    pos = next + 1;
    while (pos < limit && source[pos] !== closing) {
      if (closing === ')' && source[pos] === '(') { return undefined; }
      pos += source[pos] === '\\' ? 2 : 1;
    }
    if (pos >= limit) { return undefined; }
    pos = skipSpace(source, pos + 1, limit);
  } else { pos = next; }
  if (inline ? pos >= limit || source[pos] !== ')' : pos !== source.length) { return undefined; }
  return { url, end: inline ? pos + 1 : pos };
}

const EMAIL = /^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$/;

export function autolink(source: string, start: number): MarkdownTarget | undefined {
  let end = start + 1;
  while (end < source.length && end - start <= 8192 && !/[<>\x00-\x20]/.test(source[end])) { end++; }
  if (source[end] !== '>') { return undefined; }
  const body = source.slice(start + 1, end);
  const url = EMAIL.test(body) ? 'mailto:' + body : body;
  if (!safeMarkdownLink(url)) { return undefined; }
  return { url: url.replace(/`/g, '%60').replace(/\[/g, '%5B').replace(/\]/g, '%5D'), end: end + 1 };
}

/** 作用域限于同一条回复中的 Markdown，脚注内容不会作为跳转地址。 */
export class MarkdownReferences {
  links: Map<string, string> = new Map();
  notes: Map<string, string> = new Map();
  order: string[] = [];
  awaitingNotes: boolean = false;
  citations: number = 0;
  outline: MarkdownOutline = new MarkdownOutline();
  navigation?: MarkdownNavigation;
}
