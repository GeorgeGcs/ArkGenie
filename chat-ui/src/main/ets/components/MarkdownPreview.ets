/**
 * Adapted from Streamdown remend's inline-code, emphasis and text-only link
 * handlers (Copyright 2023 Vercel, Inc., Apache-2.0). Only the active line
 * is provisional. The block parser and the message keep the original text.
 */
import { StreamingMarkdownParser } from './StreamingMarkdownParser';

export class MarkdownPreview {
  private blocks: StreamingMarkdownParser = new StreamingMarkdownParser();

  render(source: string, streaming: boolean): string {
    if (!streaming || !source) {
      this.blocks = new StreamingMarkdownParser();
      return source;
    }
    if (source.endsWith('\n') || source.endsWith('\r')) { return source; }
    const tail = source.slice(-8193);
    const start = source.length - tail.length + Math.max(tail.lastIndexOf('\n'), tail.lastIndexOf('\r')) + 1;
    if (source.length - start > 8192) { return source; }
    const line = source.slice(start);
    if (!/[*_~\x60]|\]\(/.test(line) || /^(?: {4}|\t)/.test(line)) { return source; }
    const blocks = this.blocks.update(source);
    const block = blocks[blocks.length - 1];
    if (!block || block.kind === 'code' || block.kind === 'table' || block.kind === 'divider') { return source; }
    const preview = MarkdownPreview.inline(line);
    return preview === line ? source : source.slice(0, start) + preview;
  }

  private static inline(line: string): string {
    const text = line.trimEnd();
    if (!text || text.endsWith('\\')) { return line; }
    const pending: string[] = [];
    const labels: number[] = [];
    let code = 0;
    let codeStart = 0;
    let trailing = 0;
    let pos = 0;
    let result = text;
    while (pos < text.length) {
      const ch = text[pos];
      if (ch === '`') {
        const first = pos++;
        while (text[pos] === ch) { pos++; }
        const count = pos - first;
        if (!code) {
          if (count > 16) { return line; }
          code = count;
          codeStart = pos;
        } else if (code === count) { code = 0; }
        else if (pos === text.length) { trailing = count; }
        continue;
      }
      if (code) { pos++; continue; }
      if (ch === '\\') { pos += 2; continue; }
      if (ch === '[') {
        if (labels.length >= 16) { return line; }
        labels.push(pos++);
        continue;
      }
      if (ch === ']' && labels.length > 0) {
        const open = labels.pop() as number;
        if (text[pos + 1] !== '(') { pos++; continue; }
        let cursor = pos + 2;
        let depth = 1;
        while (depth && cursor < text.length) {
          const next = text[cursor++];
          if (next === '\\') { cursor++; continue; }
          if (next === '(' && ++depth > 16) { return line; }
          if (next === ')') { depth--; }
        }
        if (depth) {
          // Do not turn a partial URL into a working link or an image request.
          const from = open > 0 && text[open - 1] === '!' ? open - 1 : open;
          const label = text.slice(open + 1, pos);
          if (label.includes('](') || label.includes('[')) { return line; }
          result = text.slice(0, from) + label;
          break;
        }
        pos = cursor;
        continue;
      }
      if (ch !== '*' && ch !== '_' && ch !== '~') { pos++; continue; }
      const first = pos++;
      while (text[pos] === ch) { pos++; }
      const marker = text.slice(first, pos);
      if (marker.length > 3 || (ch === '~' && marker.length !== 2)) { continue; }
      const before = text[first - 1] ?? '';
      const after = text[pos] ?? '';
      const active = pending[pending.length - 1];
      if (active === marker && !/\s/.test(before)) {
        pending.pop();
      } else if (active && !after && active.startsWith(marker) && !/\s/.test(before)) {
        result += active.slice(marker.length);
        pending.pop();
      } else if (after && !/[\s*_~]/.test(after) && !/[a-zA-Z0-9]/.test(before) &&
        !(ch === '_' && /[\p{L}\p{N}]/u.test(before))) {
        if (pending.length >= 8) { return line; }
        pending.push(marker);
      }
    }
    if (code) {
      if (trailing >= code || !text.slice(codeStart, text.length - trailing).trim()) { return line; }
      result += '`'.repeat(code - trailing);
    }
    return result + pending.reverse().join('') + line.slice(text.length);
  }
}
