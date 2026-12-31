import { A2uiBinding, JsonPointer } from './JsonPointer';
import { A2uiTextFormat } from './A2uiTextFormat';
import { A2uiChecks } from './A2uiChecks';

// A2UI v1 common_types and Basic catalog, pinned in THIRD_PARTY_NOTICES.md.
// Resolve only the catalog selected by the application. No network discovery.
export const BASIC_V1: string = 'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json';
export const BASIC_V09: string = 'https://a2ui.org/specification/v0_9/catalogs/basic/catalog.json';

const REQUIRED: Map<string, string[]> = new Map<string, string[]>([
  ['Text', ['text']], ['Icon', ['name']], ['Image', ['url']], ['Video', ['url']], ['AudioPlayer', ['url']],
  ['Row', ['children']], ['Column', ['children']], ['List', ['children']], ['Card', ['child']], ['Tabs', ['tabs']],
  ['Modal', ['trigger', 'content']], ['Divider', []], ['Button', ['child', 'action']],
  ['TextField', ['label', 'value']], ['CheckBox', ['label', 'value']], ['ChoicePicker', ['value', 'options']],
  ['Slider', ['value', 'max']], ['DateTimeInput', ['value']]
]);

// Optional attributes and variants from catalogs/basic/v1/catalog.json.
const OPTIONAL: Map<string, string[]> = new Map<string, string[]>([
  ['Text', ['variant']],
  ['Image', ['description', 'fit', 'variant']],
  ['Video', ['posterUrl']],
  ['AudioPlayer', ['description']],
  ['Row', ['justify', 'align']],
  ['Column', ['justify', 'align']],
  ['List', ['direction', 'align']],
  ['Divider', ['axis']],
  ['Button', ['variant', '@checks']],
  ['TextField', ['placeholder', 'variant', '@checks']],
  ['CheckBox', ['@checks']],
  ['ChoicePicker', ['label', 'variant', 'displayStyle', 'filterable', '@checks']],
  ['Slider', ['label', 'min', 'steps', '@checks']],
  ['DateTimeInput', ['enableDate', 'enableTime', 'min', 'max', 'label', '@checks']]
]);

const VARIANTS: Map<string, string[]> = new Map<string, string[]>([
  ['Text', ['caption', 'body']],
  ['Image', ['icon', 'avatar', 'smallFeature', 'mediumFeature', 'largeFeature', 'header']],
  ['Button', ['default', 'primary', 'borderless']],
  ['TextField', ['longText', 'number', 'shortText', 'obscured']],
  ['ChoicePicker', ['multipleSelection', 'mutuallyExclusive']]
]);

const ATTRIBUTES: Map<string, string[]> = new Map<string, string[]>([
  ['fit', ['contain', 'cover', 'fill', 'none', 'scaleDown']],
  ['axis', ['horizontal', 'vertical']], ['direction', ['horizontal', 'vertical']],
  ['justify', ['start', 'end', 'center', 'spaceBetween', 'spaceAround', 'spaceEvenly', 'stretch']],
  ['align', ['start', 'center', 'end', 'stretch']],
  ['displayStyle', ['checkbox', 'chips']]
]);

const COMMON: string[] = ['id', 'component', 'weight', '@catalogId', '@metadata', '@accessibility'];

function object(value: Object): Record<string, Object> {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) { throw new Error('Expected an object'); }
  return value as Record<string, Object>;
}

function fields(item: Record<string, Object>, names: string[]): void {
  for (const key of Object.keys(item)) {
    if (!names.includes(key)) { throw new Error('Unsupported A2UI field ' + key); }
  }
}

function dynamic(value: Object, kind: string): void {
  if (value !== null && typeof value === 'object' && !Array.isArray(value)) { return; }
  if (kind === 'list' && Array.isArray(value) &&
    (value as Object[]).every((item: Object) => typeof item === 'string')) { return; }
  if (typeof value !== kind) { throw new Error('Expected a ' + kind + ' or an A2UI expression'); }
}

function property(type: string, key: string, field: Object): void {
  if (ATTRIBUTES.has(key) && !ATTRIBUTES.get(key)?.includes(field as string)) {
    throw new Error('Invalid ' + type + '.' + key);
  }
  if (['text', 'label', 'name', 'placeholder', 'url', 'posterUrl', 'description'].includes(key) ||
    (type === 'DateTimeInput' && (key === 'min' || key === 'max'))) { dynamic(field, 'string'); }
  if (key === 'value') {
    dynamic(field, type === 'CheckBox' ? 'boolean' : type === 'Slider' ? 'number' :
      type === 'ChoicePicker' ? 'list' : 'string');
  }
  if (['enableDate', 'enableTime', 'filterable'].includes(key) && typeof field !== 'boolean') {
    throw new Error('Expected a boolean ' + key);
  }
}

function metadata(value: Object): void {
  const data = object(value);
  fields(data, ['extensions']);
  if (data['extensions'] !== undefined) {
    for (const name of Object.keys(object(data['extensions']))) { A2uiProfile.identifier(name); }
  }
}

// Keep literal objects distinct from v0.9 path and call expressions, even
// after @@path has been unescaped. Only expressions in the wire tree run.
export class A2uiLiteral {
  readonly entries: Record<string, Object>;
  constructor(entries: Record<string, Object>) { this.entries = entries; }
}

export class A2uiIndex {
  readonly offset: Object;
  constructor(value: Object) {
    const args = object(value);
    fields(args, ['offset']);
    this.offset = args['offset'] ?? 0;
    if (typeof this.offset !== 'number' && A2uiBinding.path(this.offset) === undefined) {
      throw new Error('Invalid @index offset');
    }
  }

  resolve(data: Record<string, Object>, scope: string): number {
    const index = scope.slice(scope.lastIndexOf('/') + 1);
    if (!scope || !/^\d+$/.test(index)) { throw new Error('@index requires a collection scope'); }
    const path = A2uiBinding.path(this.offset);
    const offset = path === undefined ? this.offset : JsonPointer.get(data, A2uiBinding.pointer(path, scope));
    if (typeof offset !== 'number' || !Number.isFinite(offset)) { throw new Error('Invalid @index offset'); }
    return Number(index) + offset;
  }
}

export class A2uiProfile {
  readonly version: string;
  readonly catalogId: string;
  readonly strict: boolean;
  readonly modern: boolean;

  constructor(version: string = 'v0.9', catalogId: string = '') {
    if (!['v0.9', 'v0.9.1', '1.0'].includes(version)) { throw new Error('Unsupported A2UI version'); }
    this.version = version;
    this.strict = version !== 'v0.9';
    this.modern = version === '1.0';
    this.catalogId = catalogId || (this.modern ? BASIC_V1 : BASIC_V09);
    if (this.catalogId.length > 1024 || /[\u0000-\u0020]/.test(this.catalogId)) {
      throw new Error('Invalid A2UI catalog ID');
    }
  }

  static basic(): string[] { return Array.from(REQUIRED.keys()); }

  static identifier(value: Object): string {
    if (typeof value !== 'string' || value.length > 256 || !/^[\p{XID_Start}_]\p{XID_Continue}*$/u.test(value)) {
      throw new Error('Invalid A2UI 1.0 identifier');
    }
    return value;
  }

  validateCommand(name: string, body: Record<string, Object>): void {
    if (!this.strict) { return; }
    if (name === 'createSurface') {
      fields(body, this.modern ? ['surfaceId', 'catalogId', 'sendDataModel', 'components', 'dataModel', 'metadata'] :
        ['surfaceId', 'catalogId', 'sendDataModel', 'theme']);
      if ((!this.modern || body['catalogId'] !== undefined) && body['catalogId'] !== this.catalogId) {
        throw new Error('Unregistered A2UI catalog');
      }
      if (body['sendDataModel'] !== undefined && typeof body['sendDataModel'] !== 'boolean') {
        throw new Error('Expected a boolean sendDataModel');
      }
      if (body['metadata'] !== undefined) { metadata(body['metadata']); }
    } else if (name === 'updateComponents') { fields(body, ['surfaceId', 'components']); }
    else if (name === 'updateDataModel') { fields(body, ['surfaceId', 'path', 'value']); }
    else { fields(body, ['surfaceId']); }
    if (['__proto__', 'prototype', 'constructor'].includes(String(body['surfaceId']))) {
      throw new Error('Reserved surface ID');
    }
  }

  private call(value: Record<string, Object>): Object {
    fields(value, ['@call', 'args', 'catalogId']);
    const name = value['@call'];
    if (value['catalogId'] !== undefined && value['catalogId'] !== this.catalogId) {
      throw new Error('Unregistered function catalog');
    }
    const args = value['args'] === undefined ? {} as Record<string, Object> : object(value['args']);
    if (name === '@index') {
      if (value['catalogId'] !== undefined) { throw new Error('@index cannot specify a catalog'); }
      if (args['offset'] !== undefined) { this.expression(args['offset']); }
      return new A2uiIndex(args);
    }
    if (typeof name !== 'string' || (!A2uiTextFormat.names().includes(name) && !A2uiChecks.names().includes(name))) {
      throw new Error('Unregistered A2UI function');
    }
    const converted: Record<string, Object> = {};
    for (const key of Object.keys(args)) {
      A2uiProfile.identifier(key);
      converted[key] = this.expression(args[key]);
    }
    const call: Record<string, Object> = {};
    call['call'] = name;
    call['args'] = converted;
    return call;
  }

  private expression(value: Object): Object {
    if (value === null || typeof value !== 'object') { return value; }
    if (Array.isArray(value)) { return (value as Object[]).map((entry: Object) => this.expression(entry)); }
    const item = object(value);
    if (item['@call'] !== undefined) { return this.call(item); }
    if (item['@path'] !== undefined && typeof item['@path'] === 'string') {
      fields(item, ['@path']);
      A2uiBinding.pointer(item['@path'] as string, '');
      return item;
    }
    throw new Error('Expected a literal, @path or @call');
  }

  private scalar(value: Object): Object {
    const field = this.expression(value);
    if (field instanceof A2uiIndex || typeof field !== 'object' || field === null ||
      A2uiBinding.path(field) !== undefined || Array.isArray(field)) { return field; }
    return new A2uiTextFormat(object(field));
  }

  // A2UI web_core/resolution/data-context.ts, local synchronous subset.
  private contextFields(input: Record<string, Object>): Record<string, Object> {
    const entries: Record<string, Object> = {};
    for (const key of Object.keys(input)) {
      if (key.startsWith('@') && !key.startsWith('@@')) { throw new Error('Unescaped reserved context key'); }
      const target = key.startsWith('@@') ? key.slice(1) : key;
      entries[target] = this.contextValue(input[key]);
    }
    return entries;
  }

  private contextValue(value: Object): Object {
    if (Array.isArray(value)) { return (value as Object[]).map((entry: Object) => this.contextValue(entry)); }
    if (typeof value !== 'object' || value === null) { return value; }
    const item = object(value);
    if (item['@path'] !== undefined || item['@call'] !== undefined) { return this.scalar(item); }
    return new A2uiLiteral(this.contextFields(item));
  }

  private checks(value: Object): Object[] {
    if (!Array.isArray(value) || value.length > 16) { throw new Error('Invalid @checks'); }
    return (value as Object[]).map((entry: Object): Object => {
      const check = object(entry);
      fields(check, ['condition', 'message']);
      const rule: Record<string, Object> = {};
      object(check['condition']);
      rule['condition'] = this.expression(check['condition']);
      if (check['message'] !== undefined && typeof check['message'] !== 'string') {
        throw new Error('Expected a validation message');
      }
      rule['message'] = check['message'] ?? '请检查输入';
      return rule;
    });
  }

  private action(value: Object): Object {
    const action = object(value);
    fields(action, ['event']);
    const event = object(action['event']);
    fields(event, ['name', 'userMessage', 'context']);
    const result: Record<string, Object> = {};
    result['name'] = event['name'];
    if (event['userMessage'] !== undefined) {
      dynamic(event['userMessage'], 'string');
      result['userMessage'] = this.expression(event['userMessage']);
    }
    if (event['context'] !== undefined) {
      result['context'] = this.contextFields(object(event['context']));
    }
    const out: Record<string, Object> = {};
    out['event'] = result;
    return out;
  }

  component(value: Record<string, Object>, custom: (name: string) => string | undefined): Record<string, Object> {
    if (!this.modern) { return value; }
    A2uiProfile.identifier(value['id']);
    const type = A2uiProfile.identifier(value['component']);
    if (!REQUIRED.has(type) && !custom(type)) { throw new Error('Unregistered A2UI component ' + type); }
    if (value['@catalogId'] !== undefined && value['@catalogId'] !== this.catalogId) {
      throw new Error('Unregistered component catalog');
    }
    const required = REQUIRED.get(type) ?? [];
    if (REQUIRED.has(type)) {
      fields(value, COMMON.concat(required, OPTIONAL.get(type) ?? []));
      if (value['variant'] !== undefined && !VARIANTS.get(type)?.includes(value['variant'] as string)) {
        throw new Error('Unsupported ' + type + ' variant');
      }
      if (value['weight'] !== undefined && typeof value['weight'] !== 'number') { throw new Error('Invalid weight'); }
      if (type === 'Slider' && (typeof value['max'] !== 'number' ||
        (value['min'] !== undefined && typeof value['min'] !== 'number'))) { throw new Error('Invalid slider bounds'); }
    }
    for (const name of required) {
      if (value[name] === undefined || value[name] === null) { throw new Error('Missing ' + type + '.' + name); }
    }
    const item: Record<string, Object> = {};
    for (const key of Object.keys(value)) {
      const field = value[key];
      if (REQUIRED.has(type)) { property(type, key, field); }
      if (key === '@catalogId') { continue; }
      if (key === '@metadata') { metadata(field); continue; }
      if (key === '@accessibility') {
        const attributes = object(field);
        fields(attributes, ['label', 'description', 'live', 'hidden']);
        for (const name of ['label', 'description']) {
          if (attributes[name] !== undefined) {
            dynamic(attributes[name], 'string');
            item['@' + name] = this.scalar(attributes[name]);
          }
        }
        if (attributes['hidden'] !== undefined) {
          dynamic(attributes['hidden'], 'boolean');
          item['@hidden'] = this.expression(attributes['hidden']);
        }
        if (attributes['live'] !== undefined && !['off', 'polite', 'assertive'].includes(attributes['live'] as string)) {
          throw new Error('Invalid live region');
        }
        continue;
      }
      if (key === '@checks') { item['checks'] = this.checks(field); }
      else if (key.startsWith('@') || ['checks', 'styles', 'enabled', 'functionCall'].includes(key)) {
        throw new Error('Unexpected A2UI 1.0 key ' + key);
      } else if (key === 'action') { item[key] = this.action(field); }
      else if (key === 'children' && !Array.isArray(field)) {
        const template = object(field);
        fields(template, ['componentId', 'path']);
        if (typeof template['path'] !== 'string') { throw new Error('Missing template path'); }
        item[key] = template;
      } else if (key === 'tabs' || key === 'options') {
        if (!Array.isArray(field)) { throw new Error('Expected an array of options'); }
        const label = key === 'tabs' ? 'title' : 'label';
        const target = key === 'tabs' ? 'child' : 'value';
        item[key] = (field as Object[]).map((entry: Object): Record<string, Object> => {
          const option = object(entry);
          fields(option, [label, target]);
          const result: Record<string, Object> = {};
          dynamic(option[label], 'string');
          result[label] = this.scalar(option[label]);
          result[target] = option[target];
          return result;
        });
      } else if (key === 'text') { item[key] = this.expression(field); }
      else { item[key] = this.scalar(field); }
    }
    return item;
  }
}
