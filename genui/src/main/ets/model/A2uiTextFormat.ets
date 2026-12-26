/**
 * Adapted from the AGenUI data value parser and its formatNumber, formatCurrency
 * and pluralize built-ins (Apache-2.0). Template arguments adapted from
 * A2UIRender NativeFormatStringFunction, Copyright (c) 2026 Huawei Device
 * Co., Ltd. Only the four local formatters below can run inside a string.
 */
import { A2uiBinding, JsonPointer } from './JsonPointer';
import { A2uiDateFormat } from './A2uiDateFormat';

interface TextPart {
  text: string;
  path?: string;
  format?: A2uiTextFormat;
}

export class A2uiTextFormat {
  static names(): string[] {
    return ['formatString', 'formatDate', 'formatNumber', 'formatCurrency', 'pluralize'];
  }

  private name: string;
  private parts: TextPart[] = [];
  readonly paths: string[] = [];
  private source?: Object;
  private date?: A2uiDateFormat;
  private path?: string;
  private decimals: number = 2;
  private grouping: boolean = true;
  private prefix: string = '';
  private forms: string[] = [];

  constructor(command: Record<string, Object>) {
    const name = command['call'];
    const args = command['args'];
    if (typeof name !== 'string' || !A2uiTextFormat.names().includes(name) ||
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
    if (this.name === 'formatDate') { this.date = new A2uiDateFormat(args['format']); }
    if (this.date ? typeof value === 'string' : typeof value === 'number') { this.source = value; }
    else {
      this.path = A2uiBinding.path(value);
      if (this.path === undefined) { throw new Error('Expected a scalar or binding'); }
      this.addPath(this.path);
    }
    if (this.date) { return; }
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

  private addPath(path: string): void {
    A2uiBinding.pointer(path, '');
    this.paths.push(path);
  }

  private templatePath(path: string): string {
    const name = path.trim();
    if (!name || /[{}]/.test(name) || (!name.startsWith('/') && /[()'":, \t\r\n]/.test(name))) {
      throw new Error('Expected a binding in text template');
    }
    this.addPath(name);
    return name;
  }

  private formatCall(expression: string): A2uiTextFormat {
    const match = expression.match(/^(formatDate|formatNumber|formatCurrency|pluralize)\(([\s\S]*)\)$/);
    if (!match) { throw new Error('Unknown format in text template'); }
    const name = match[1];
    const allowed = name === 'formatDate' ? ['format'] : name === 'pluralize' ? ['zero', 'one', 'two', 'other'] :
      (name === 'formatCurrency' ? ['currency', 'decimals', 'grouping'] : ['decimals', 'grouping']);
    const args: Record<string, Object> = {};
    let rest = match[2].trim();
    while (rest) {
      const keyEnd = rest.indexOf(':');
      if (keyEnd < 1) { throw new Error('Missing format argument name'); }
      const key = rest.slice(0, keyEnd).trim();
      rest = rest.slice(keyEnd + 1).trimStart();
      if (Object.keys(args).includes(key) || (key !== 'value' && !allowed.includes(key))) {
        throw new Error('Invalid format argument');
      }
      if (key === 'value' && rest.startsWith('$' + '{')) {
        const end = rest.indexOf('}', 2);
        if (end === -1) { throw new Error('Unclosed format binding'); }
        const binding: Record<string, Object> = {};
        binding['path'] = this.templatePath(rest.slice(2, end));
        args[key] = binding;
        rest = rest.slice(end + 1);
      } else if (rest.startsWith("'") && key !== 'value' && key !== 'decimals' && key !== 'grouping') {
        const end = rest.indexOf("'", 1);
        if (end === -1) { throw new Error('Unclosed format argument'); }
        args[key] = rest.slice(1, end);
        rest = rest.slice(end + 1);
      } else {
        const end = rest.indexOf(',');
        const part = (end < 0 ? rest : rest.slice(0, end)).trim();
        if (key === 'decimals' && /^\d{1,2}$/.test(part)) { args[key] = Number(part); }
        else if (key === 'grouping' && /^(true|false)$/.test(part)) { args[key] = part === 'true'; }
        else { throw new Error('Invalid format argument value'); }
        rest = end < 0 ? '' : rest.slice(end);
      }
      rest = rest.trimStart();
      if (!rest) { break; }
      if (!rest.startsWith(',') || !rest.slice(1).trim()) { throw new Error('Invalid argument separator'); }
      rest = rest.slice(1).trimStart();
    }
    const command: Record<string, Object> = {};
    command['call'] = name;
    command['args'] = args;
    return new A2uiTextFormat(command);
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
      let end = pos + 2;
      let depth = 1;
      for (; end < value.length; end++) {
        if (value[end] === '{' && ++depth > 2) { throw new Error('Nested format calls are not supported'); }
        if (value[end] === '}' && --depth === 0) { break; }
      }
      if (depth > 0) {
        if (value.slice(pos + 2).includes('{')) { throw new Error('Unclosed format expression'); }
        text += value.slice(pos);
        break;
      }
      if (this.parts.length >= 64) { throw new Error('Too many text bindings'); }
      const expression = value.slice(pos + 2, end).trim();
      if (!expression.startsWith('/') && expression.includes('(')) {
        this.parts.push({ text, format: this.formatCall(expression) });
      } else {
        this.parts.push({ text, path: this.templatePath(expression) });
      }
      text = '';
      pos = end + 1;
    }
    this.parts.push({ text });
  }

  render(data: Record<string, Object>, scope: string = ''): string {
    if (this.name === 'formatString') {
      let result = '';
      for (const part of this.parts) {
        result += part.text;
        const value = part.format ? part.format.render(data, scope) :
          (part.path ? JsonPointer.get(data, A2uiBinding.pointer(part.path, scope)) : undefined);
        if (typeof value === 'string' || typeof value === 'number' || typeof value === 'boolean') {
          result += String(value);
        }
        if (result.length > 16384) { return result.slice(0, 16384); }
      }
      return result;
    }
    const number = this.path !== undefined ? JsonPointer.get(data, A2uiBinding.pointer(this.path, scope)) : this.source;
    if (this.date) { return this.date.render(number); }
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
