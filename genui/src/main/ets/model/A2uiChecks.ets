/**
 * Adapted from A2UIRender ChecksEngine and Native*Function validators.
 * Copyright (c) 2026 Huawei Device Co., Ltd. Licensed under Apache-2.0.
 * Conditions are parsed once and evaluated against the current list scope.
 */
import { analyzeRegex, countCodePoints, MAX_REGEX_VALUE_CODE_POINTS } from './regex_subset';
import { A2uiBinding } from './JsonPointer';

type Resolver = (value: Object) => Object | undefined;
type Test = (resolve: Resolver, current: Object | undefined) => boolean | undefined;

interface CheckRule {
  binding?: Object;
  test: Test;
  message: string;
}

function object(value: Object): Record<string, Object> {
  if (!value || typeof value !== 'object' || Array.isArray(value)) { throw new Error('Invalid check object'); }
  return value as Record<string, Object>;
}

function bound(value: Object | undefined, length: boolean): number | undefined {
  if (value === undefined) { return undefined; }
  if (typeof value !== 'number' || !Number.isFinite(value) ||
    (length && (!Number.isInteger(value) || value < 0 || value > 1048576))) {
    throw new Error('Invalid check bound');
  }
  return value;
}

function present(value: Object | undefined): boolean {
  if (value === undefined || value === null || value === '') { return false; }
  if (Array.isArray(value)) { return value.length > 0; }
  return typeof value !== 'object' || Object.keys(value).length > 0;
}

function validEmail(value: Object | undefined): boolean {
  if (typeof value !== 'string' || value.length > 254) { return false; }
  const parts = value.split('@');
  if (parts.length !== 2 || !/^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]{1,64}$/.test(parts[0]) ||
    parts[0].startsWith('.') || parts[0].endsWith('.') || parts[0].includes('..')) { return false; }
  const labels = parts[1].split('.');
  return labels.length >= 2 && labels.every((label: string) =>
    /^[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$/.test(label));
}

function measure(value: Object | undefined, length: boolean, max?: number): number | undefined {
  if (length) {
    if (typeof value !== 'string') { return undefined; }
    // Count code points instead of UTF-8 bytes or UTF-16 surrogate pairs.
    let count = 0;
    for (const ch of value) {
      count++;
      if (max !== undefined && count > max) { break; }
    }
    return count;
  }
  if (typeof value === 'number') { return value; }
  if (typeof value !== 'string' || value.length > 128 ||
    !/^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?$/.test(value.trim())) { return undefined; }
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : undefined;
}

// A2UI web_core basic_functions.ts (Apache-2.0). Hold the compiled expression
// on its rule, so it is released with the surface and never shared across chats.
function regexCheck(pattern: Object): (input: Object | undefined) => boolean {
  if (typeof pattern !== 'string' || !analyzeRegex(pattern).ok) {
    throw new Error('Invalid or unsupported regex pattern');
  }
  const expression = new RegExp(pattern, 'u');
  return (input: Object | undefined): boolean => {
    if (input !== null && typeof input === 'object') { return false; }
    const text = String(input ?? '');
    return text.length <= MAX_REGEX_VALUE_CODE_POINTS * 2 &&
      countCodePoints(text) <= MAX_REGEX_VALUE_CODE_POINTS && expression.test(text);
  };
}

export class A2uiChecks {
  static names(): string[] {
    return ['required', 'length', 'numeric', 'email', 'regex', 'and', 'or', 'not'];
  }

  private rules: CheckRule[] = [];
  private count: number = 0;
  readonly paths: string[] = [];

  constructor(value: Object, field: boolean, modern: boolean = false) {
    if (!Array.isArray(value) || value.length > 16) { throw new Error('Invalid check count'); }
    for (const entry of value as Object[]) {
      const item = object(entry);
      const message = item['message'];
      if (typeof message !== 'string' || !message.trim() || message.length > 256 ||
        item['condition'] === undefined || Object.keys(item).length !== 2) { throw new Error('Invalid check rule'); }
      const condition = item['condition'];
      const binding = modern && A2uiBinding.path(condition) !== undefined ? condition : undefined;
      this.rules.push({ test: this.compile(condition, field, 0), message, binding });
    }
  }

  firstError(resolve: Resolver, current?: Object): string {
    for (const rule of this.rules) {
      if (rule.binding !== undefined) {
        // Basic 1.0 accepts either a boolean or a path-bound ValidationResult.
        const value = resolve(rule.binding);
        if (value === true) { continue; }
        if (value && typeof value === 'object' && !Array.isArray(value)) {
          const status = value as Record<string, Object>;
          if (status['valid'] === true) { continue; }
          const message = status['message'];
          if (status['valid'] === false && typeof message === 'string' && message.trim()) {
            return message.slice(0, 256);
          }
        }
        return rule.message;
      }
      if (rule.test(resolve, current) !== true) { return rule.message; }
    }
    return '';
  }

  private compile(value: Object, field: boolean, depth: number): Test {
    if (++this.count > 64 || depth > 6) { throw new Error('Check expression exceeds limits'); }
    if (typeof value === 'boolean') { return (): boolean => value; }
    const path = A2uiBinding.path(value);
    if (path !== undefined) {
      this.paths.push(path);
      return (resolve: Resolver): boolean | undefined => {
        const result = resolve(value);
        return typeof result === 'boolean' ? result : undefined;
      };
    }
    const condition = object(value);
    const name = condition['call'];
    if (typeof name !== 'string' || (condition['returnType'] !== undefined && condition['returnType'] !== 'boolean') ||
      Object.keys(condition).some((key: string) => !['call', 'args', 'returnType'].includes(key))) {
      throw new Error('Expected a boolean check');
    }
    const args: Record<string, Object> = condition['args'] === undefined ? {} : object(condition['args']);
    if (!A2uiChecks.names().includes(name)) {
      throw new Error('Unsupported check function');
    }
    const keys = name === 'and' || name === 'or' ? ['values'] :
      name === 'regex' ? ['value', 'pattern'] :
      (name === 'length' || name === 'numeric' ? ['value', 'min', 'max'] : ['value']);
    if (Object.keys(args).some((key: string) => !keys.includes(key))) { throw new Error('Invalid check argument'); }
    if (name === 'not') {
      const test = this.compile(args['value'], field, depth + 1);
      return (resolve: Resolver, current: Object | undefined): boolean | undefined => {
        const result = test(resolve, current);
        return result === undefined ? undefined : !result;
      };
    }
    if (name === 'and' || name === 'or') {
      const items = args['values'];
      if (!Array.isArray(items) || items.length < 2 || items.length > 16) { throw new Error('Invalid logical check'); }
      const tests = (items as Object[]).map((item: Object): Test => this.compile(item, field, depth + 1));
      return (resolve: Resolver, current: Object | undefined): boolean | undefined => {
        let unknown = false;
        for (const test of tests) {
          const result = test(resolve, current);
          if (result === undefined) { unknown = true; }
          else if (result === (name === 'or')) { return result; }
        }
        return unknown ? undefined : name === 'and';
      };
    }
    const target = args['value'];
    if (target === undefined && !field) { throw new Error('Button check needs a value'); }
    if (target !== null && typeof target === 'object') {
      const binding = A2uiBinding.path(target);
      if (binding === undefined) { throw new Error('Expected a check value or path'); }
      this.paths.push(binding);
    }
    if (name === 'regex') {
      const matches = regexCheck(args['pattern']);
      return (resolve: Resolver, current: Object | undefined): boolean =>
        matches(target === undefined ? current : resolve(target));
    }
    const min = bound(args['min'], name === 'length');
    const max = bound(args['max'], name === 'length');
    if (min !== undefined && max !== undefined && min > max) { throw new Error('Invalid check range'); }
    return (resolve: Resolver, current: Object | undefined): boolean => {
      const input = target === undefined ? current : resolve(target);
      if (name === 'required') { return present(input); }
      if (name === 'email') { return validEmail(input); }
      const n = measure(input, name === 'length', max);
      return n !== undefined && (min === undefined || n >= min) && (max === undefined || n <= max);
    };
  }
}
