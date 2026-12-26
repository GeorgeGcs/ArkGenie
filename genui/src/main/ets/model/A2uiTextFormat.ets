/**
 * Adapted from the AGenUI data value parser and its formatNumber, formatCurrency
 * and pluralize built-ins (Apache-2.0). Only pointer interpolation and local text
 * formatting are supported. Expressions never resolve to host functions.
 */
import { A2uiBinding, JsonPointer } from './JsonPointer';

interface TextPart {
  text: string;
  path?: string;
}

export class A2uiTextFormat {
  private name: string;
  private parts: TextPart[] = [];
  private source?: number;
  private path?: string;
  private decimals: number = 2;
  private grouping: boolean = true;
  private prefix: string = '';
  private forms: string[] = [];

  constructor(command: Record<string, Object>) {
    const name = command['call'];
    const args = command['args'];
    if (typeof name !== 'string' || !['formatString', 'formatNumber', 'formatCurrency', 'pluralize'].includes(name) ||
      !args || typeof args !== 'object' || Array.isArray(args) ||
      (command['returnType'] !== undefined && command['returnType'] !== 'string')) {
      throw new Error('Unsupported text format');
    }
    this.name = name;
    this.parse(args as Record<string, Object>);
  }

  private parse(args: Record<string, Object>): void {
    const value = args['value'];
    if (this.name === 'formatString') {
      if (typeof value !== 'string' || value.length > 8192) { throw new Error('Invalid text template'); }
      this.split(value);
      return;
    }
    if (typeof value === 'number') { this.source = value; }
    else {
      this.path = A2uiBinding.path(value);
      if (this.path === undefined) { throw new Error('Expected a number or binding'); }
      JsonPointer.parts(this.path);
    }
    if (this.name === 'pluralize') {
      const other = args['other'];
      if (typeof other !== 'string') { throw new Error('Missing plural fallback'); }
      for (const key of ['zero', 'one', 'two']) {
        const form = args[key] ?? other;
        if (typeof form !== 'string') { throw new Error('Expected a plural string'); }
        this.forms.push(form);
      }
      this.forms.push(other);
      return;
    }
    const decimals = args['decimals'] ?? 2;
    if (typeof decimals !== 'number' || !Number.isInteger(decimals) || decimals < 0 || decimals > 10) {
      throw new Error('Expected 0 to 10 decimal places');
    }
    this.decimals = decimals;
    this.grouping = args['grouping'] !== false;
    if (this.name === 'formatCurrency') {
      const currency = args['currency'];
      if (typeof currency !== 'string' || !/^[a-zA-Z]{3}$/.test(currency)) { throw new Error('Invalid currency code'); }
      this.prefix = currency + ' ';
    }
  }

  private split(value: string): void {
    let text = '';
    let pos = 0;
    while (pos < value.length) {
      if (value[pos] === '\\' && value[pos + 1] === '$' && value[pos + 2] === '{') {
        text += '$' + '{';
        pos += 3;
        continue;
      }
      if (value[pos] !== '$' || value[pos + 1] !== '{') { text += value[pos++]; continue; }
      const end = value.indexOf('}', pos + 2);
      if (end < 0) { text += value.slice(pos); break; }
      const path = value.slice(pos + 2, end).trim();
      if (!path.startsWith('/') || path.includes('{') || this.parts.length >= 64) {
        throw new Error('Expected a JSON pointer in text template');
      }
      JsonPointer.parts(path);
      this.parts.push({ text, path });
      text = '';
      pos = end + 1;
    }
    this.parts.push({ text });
  }

  render(data: Record<string, Object>): string {
    if (this.name === 'formatString') {
      let result = '';
      for (const part of this.parts) {
        result += part.text;
        const value = part.path ? JsonPointer.get(data, part.path) : undefined;
        if (typeof value === 'string' || typeof value === 'number' || typeof value === 'boolean') {
          result += String(value);
        }
        if (result.length > 16384) { return result.slice(0, 16384); }
      }
      return result;
    }
    const number = this.path !== undefined ? JsonPointer.get(data, this.path) : this.source;
    if (typeof number !== 'number' || !Number.isFinite(number)) { return ''; }
    if (this.name === 'pluralize') {
      const count = Math.round(number);
      return this.forms[count >= 0 && count <= 2 ? count : 3];
    }
    let text = number.toFixed(this.decimals);
    if (this.grouping && !text.includes('e')) {
      const start = text.startsWith('-') ? 1 : 0;
      const dot = text.indexOf('.');
      for (let i = (dot < 0 ? text.length : dot) - 3; i > start; i -= 3) {
        text = text.slice(0, i) + ',' + text.slice(i);
      }
    }
    return this.prefix + text;
  }
}
