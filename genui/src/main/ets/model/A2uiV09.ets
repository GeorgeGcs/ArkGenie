import { A2uiIndex, A2uiLiteral, A2uiProfile } from './A2uiProfile';
import { A2uiChoices, A2uiOption } from './A2uiChoices';
import { A2uiChecks } from './A2uiChecks';
import { A2uiTextFormat } from './A2uiTextFormat';
import { A2uiDataModel } from './A2uiDataModel';
import { A2uiBinding, JsonPointer } from './JsonPointer';

export interface A2uiInsets {
  top: number;
  right: number;
  bottom: number;
  left: number;
}

export interface A2uiStyle {
  gap?: number;
  color?: string;
  background?: string;
  radius?: number;
  padding?: A2uiInsets;
  fontSize?: number;
  bold?: boolean;
  align?: string;
  justify?: string;
  textAlign?: string;
  imageFit?: string;
  imageVariant?: string;
  choiceStyle?: string;
  filterable?: boolean;
  accessibilityLabel?: Object;
  accessibilityDescription?: Object;
  accessibilityHidden?: Object;
  weight?: number;
}

export interface CatalogNode {
  extension?: string;
  id: string;
  type: string;
  children: string[];
  props: Record<string, Object>;
  style: A2uiStyle;
  templatePath?: string;
  context?: Record<string, Object>;
  options?: A2uiOption[];
  table?: string[][];
  textFormat?: A2uiTextFormat;
  checks?: A2uiChecks;
  source?: string;
}

export interface CatalogCommand {
  name: string;
  surfaceId: string;
  nodes?: CatalogNode[];
  path?: string;
  value?: Object;
  data?: Record<string, Object>;
  remove?: boolean;
  sendDataModel?: boolean;
}

function record(value: Object, name: string): Record<string, Object> {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    throw new Error(name + ' must be an object');
  }
  return value as Record<string, Object>;
}

function identifier(value: Object): string {
  if (typeof value !== 'string' || !value.trim() || value.length > 256 || /[\u0000-\u001f]/.test(value)) {
    throw new Error('Invalid A2UI identifier');
  }
  return value;
}

function text(value: Object): string | undefined {
  return typeof value === 'string' ? value : undefined;
}

// AGenUI HarmonyOS UnitConverter::a2uiToVp. Weights are dimensionless.
function dimension(value: Object, limit: number, weight: boolean = false): number | undefined {
  const scale = weight ? 1 : 0.5;
  if (typeof value === 'number' && Number.isFinite(value)) { return Math.min(limit, Math.max(0, value * scale)); }
  if (typeof value !== 'string' || !/^\d{1,5}(\.\d+)?(px|vp|fp)?$/.test(value)) { return undefined; }
  return Math.min(limit, parseFloat(value) * (/[vf]p$/.test(value) ? 1 : scale));
}

function color(value: Object): string | undefined {
  if (typeof value !== 'string') { return undefined; }
  if (/^#(?:[a-f0-9]{6}|[a-f0-9]{8})$/i.test(value)) { return value; }
  const rgba = value.match(/^rgba\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(0?\.\d+|[01])\s*\)$/);
  if (!rgba) { return undefined; }
  const channels = [Math.round(Number(rgba[4]) * 255), Number(rgba[1]), Number(rgba[2]), Number(rgba[3])];
  if (channels.some((n: number) => n > 255)) { return undefined; }
  return '#' + channels.map((n: number) => n.toString(16).padStart(2, '0')).join('');
}

// AGenUI edge-insets shorthand (Apache-2.0), adapted to bounded vp values without expressions.
function padding(value: Object): A2uiInsets | undefined {
  if (typeof value !== 'string' && typeof value !== 'number') { return undefined; }
  const parts = String(value).trim().split(/\s+/);
  if (parts.length > 4) { return undefined; }
  const sizes: number[] = [];
  for (const part of parts) {
    const size = dimension(part, 48);
    if (size === undefined) { return undefined; }
    sizes.push(size);
  }
  return { top: sizes[0], right: sizes[1] ?? sizes[0], bottom: sizes[2] ?? sizes[0],
    left: sizes[3] ?? sizes[1] ?? sizes[0] };
}

const TYPES: Map<string, string> = new Map<string, string>([
  ['Text', 'text'], ['Markdown', 'markdown'], ['Card', 'card'], ['Column', 'column'], ['Row', 'row'],
  ['Button', 'button'], ['TextField', 'input'], ['DateTimeInput', 'dateTime'], ['CheckBox', 'checkbox'], ['List', 'list'],
  ['Divider', 'divider'], ['Image', 'image'], ['Video', 'video'], ['AudioPlayer', 'audioPlayer'],
  ['Icon', 'icon'], ['Slider', 'slider'],
  ['ChoicePicker', 'choicePicker'], ['Tabs', 'tabs'], ['Table', 'table'], ['Modal', 'modal']
]);

/** The mobile v0.9 catalog is mapped to native components only. */
export class A2uiV09 {
  static commands(): string[] {
    return ['createSurface', 'updateComponents', 'updateDataModel', 'deleteSurface'];
  }

  static componentNames(): string[] {
    const names: string[] = [];
    for (const name of TYPES.keys()) { names.push(name); }
    return names;
  }

  static decode(envelope: Record<string, Object>, custom: (name: string) => string | undefined = () => undefined,
    profile: A2uiProfile = new A2uiProfile()): CatalogCommand {
    A2uiDataModel.validate(envelope);
    if (envelope['version'] !== profile.version) { throw new Error('Expected A2UI version ' + profile.version); }
    const keys = Object.keys(envelope).filter((key: string) => key !== 'version');
    if (keys.length !== 1 || !A2uiV09.commands().includes(keys[0])) {
      throw new Error('Expected one supported ' + profile.version + ' command');
    }
    const name = keys[0];
    const payload = record(envelope[name], name);
    const command: CatalogCommand = { name, surfaceId: identifier(payload['surfaceId']) };
    profile.validateCommand(name, payload);
    if (name === 'createSurface' && profile.strict) {
      command.sendDataModel = payload['sendDataModel'] === true;
      if (payload['dataModel'] !== undefined) { command.data = A2uiDataModel.object(payload['dataModel']); }
    }
    if (name === 'updateComponents' || (name === 'createSurface' && profile.modern && payload['components'] !== undefined)) {
      const items = payload['components'];
      if (!Array.isArray(items) || items.length === 0 || items.length > 1024) {
        throw new Error('Expected 1 to 1024 components');
      }
      command.nodes = (items as Object[]).map((item: Object): CatalogNode => {
        const node = A2uiV09.component(profile.component(record(item, 'component'), custom), custom, profile.modern);
        if (profile.modern) {
          for (const child of node.children) { A2uiProfile.identifier(child); }
          node.source = JSON.stringify(item);
        }
        return node;
      });
    } else if (name === 'updateDataModel') {
      const path = payload['path'] === undefined ? '/' : payload['path'];
      if (typeof path !== 'string' || (payload['value'] === undefined && profile.version !== 'v0.9.1')) {
        throw new Error('Expected data path and value');
      }
      if ((profile.modern && payload['value'] === null) ||
        (profile.version === 'v0.9.1' && payload['value'] === undefined)) { command.remove = true; }
      command.path = path === '/' ? '' : path;
      JsonPointer.parts(command.path);
      command.value = payload['value'];
    }
    return command;
  }

  static property(value: Object): void {
    if (value === null || typeof value !== 'object' || value instanceof A2uiIndex ||
      value instanceof A2uiTextFormat) { return; }
    const path = A2uiBinding.path(value);
    if (path === undefined) { throw new Error('Expected a literal or a path binding'); }
    A2uiBinding.pointer(path, '');
  }

  private static table(columns: Object, rows: Object): string[][] {
    if (!Array.isArray(columns) || columns.length === 0 || columns.length > 24 ||
      !Array.isArray(rows) || (rows.length + 1) * columns.length > 1024) {
      throw new Error('Invalid table dimensions');
    }
    const table: string[][] = [];
    const allRows: Object[] = [columns];
    allRows.push(...(rows as Object[]));
    for (const row of allRows) {
      if (!Array.isArray(row) || row.length !== columns.length ||
        (row as Object[]).some((cell: Object) => typeof cell !== 'string')) {
        throw new Error('Expected a rectangular table of strings');
      }
      table.push((row as string[]).slice());
    }
    return table;
  }

  private static options(value: Object, tabs: boolean): A2uiOption[] {
    if (!Array.isArray(value) || !value.length || value.length > 128) { throw new Error('Invalid option count'); }
    const seen: Set<string> = new Set();
    const options: A2uiOption[] = [];
    for (const item of value as Object[]) {
      const option = record(item, 'option');
      const label = tabs ? option['title'] : option['label'];
      if (typeof label !== 'string' && !(label instanceof A2uiTextFormat) && A2uiBinding.path(label) === undefined) {
        throw new Error('Expected an option label');
      }
      A2uiV09.property(label);
      const key = identifier(tabs ? option['child'] : option['value']);
      if (seen.has(key)) { throw new Error('Duplicate option value'); }
      seen.add(key);
      options.push({ label, value: key });
    }
    return options;
  }

  private static component(item: Record<string, Object>, custom: (name: string) => string | undefined,
    modern: boolean): CatalogNode {
    const id = identifier(item['id']);
    const name = identifier(item['component']);
    const type = TYPES.get(name) ?? custom(name);
    if (!type) { throw new Error('Unsupported ' + (modern ? '1.0' : 'v0.9') + ' component on ' + id); }
    const props: Record<string, Object> = {};
    const styles: Record<string, Object> = item['styles'] === undefined ? {} : record(item['styles'], 'styles');
    const weight = styles['font-weight'];
    const variant = text(item['variant']) ?? '';
    const heading = /^h[1-5]$/.test(variant);
    const gradient = text(styles['background-image'])?.match(/linear-gradient\([^#]*(#[0-9a-f]{6})\b/i);
    const style: A2uiStyle = {
      gap: dimension(styles['gap'], 48), color: color(styles['color']),
      background: color(styles['background-color']) ?? (gradient ? gradient[1] : undefined),
      radius: dimension(styles['border-radius'], 48), padding: padding(styles['padding']),
      align: text(item['align']), justify: text(item['justify']), textAlign: text(styles['text-align']),
      weight: dimension(styles['flex-grow'] ?? styles['flex'] ?? item['weight'], 12, true),
      fontSize: dimension(styles['font-size'], 40) ?? (heading ? 26 - 2 * Number(variant[1]) :
        (variant === 'caption' ? 12 : undefined)),
      bold: heading || weight === 'bold' || ((typeof weight === 'number' || typeof weight === 'string') && Number(weight) >= 600)
    };
    const node: CatalogNode = { id, type, children: [], props, style };
    if (modern) {
      style.accessibilityLabel = item['@label'];
      style.accessibilityDescription = item['@description'];
      style.accessibilityHidden = item['@hidden'];
      if (style.accessibilityHidden !== undefined && typeof style.accessibilityHidden !== 'boolean' &&
        A2uiBinding.path(style.accessibilityHidden) === undefined) { throw new Error('Invalid accessibility flag'); }
    }
    if (!TYPES.has(name)) {
      node.extension = name;
      const fields = type === 'grid' ? ['title', 'description'] : ['label', 'min', 'max', 'value'];
      for (const key of Object.keys(item)) {
        if (!['id', 'component', 'styles'].includes(key) && !(modern && ['@label', '@description', '@hidden'].includes(key))) {
          if ((key === 'children' && type === 'grid') || (key === 'checks' && type === 'slider')) { continue; }
          if (type !== name && !fields.includes(key)) { throw new Error('Unexpected extension property on ' + id); }
          const value = item[key];
          if (type !== name && A2uiBinding.path(value) === undefined) {
            const numeric = type === 'slider' && key !== 'label';
            if ((numeric && typeof value !== 'number') || (!numeric && typeof value !== 'string')) {
              throw new Error('Invalid ' + key + ' on ' + id);
            }
          }
          A2uiV09.property(value);
          props[key] = value;
        }
      }
    }
    if (type === 'modal') {
      node.children = [identifier(item['trigger']), identifier(item['content'])];
      if (node.children[0] === node.children[1]) { throw new Error('Modal trigger cannot be its content'); }
    }
    if (item['checks'] !== undefined) {
      if (!['input', 'dateTime', 'slider', 'checkbox', 'choicePicker', 'button'].includes(type)) {
        throw new Error('Unexpected checks on ' + id);
      }
      node.checks = new A2uiChecks(item['checks'], type !== 'button', modern);
      for (const path of node.checks.paths) { A2uiBinding.pointer(path, ''); }
    }
    const children = item['children'];
    if (type === 'grid' && (!Array.isArray(children) || !children.length || children.length > 4)) {
      throw new Error('Expected one to four grid children');
    }
    if (children !== undefined) {
      if (!['row', 'column', 'list', 'card', 'grid'].includes(type)) { throw new Error('Unexpected children on ' + id); }
      // Row、Column 和 List 只消费 children，部分上游样例还带有过期的 child 字段。
      if (type === 'card' && item['child'] !== undefined) { throw new Error('Ambiguous card children'); }
      if (Array.isArray(children)) {
        node.children = (children as Object[]).map((value: Object): string => identifier(value));
      } else {
        const template = record(children, 'children');
        const path = template['path'];
        if (typeof path !== 'string') { throw new Error('Template requires a path'); }
        A2uiBinding.pointer(path, '');
        node.templatePath = path;
        node.children = [identifier(template['componentId'])];
      }
    } else if (item['child'] !== undefined) {
      if (type !== 'card' && type !== 'button') { throw new Error('Unexpected child on ' + id); }
      node.children = [identifier(item['child'])];
    }
    if (type === 'table') {
      node.table = A2uiV09.table(item['columns'], item['rows']);
    }
    if (type === 'tabs') {
      node.options = A2uiV09.options(item['tabs'], true);
      node.children = node.options.map((option: A2uiOption) => option.value);
      props['value'] = item['selectedIndex'] ?? 0;
      const selected = props['value'];
      if (A2uiBinding.path(selected) === undefined && (typeof selected !== 'number' ||
        !Number.isInteger(selected) || selected < 0 || selected >= node.options.length)) {
        throw new Error('Invalid selected tab');
      }
    }
    if (type === 'choicePicker') {
      if (modern) {
        style.choiceStyle = text(item['displayStyle']) ?? 'checkbox';
        style.filterable = item['filterable'] === true;
      }
      node.options = A2uiV09.options(item['options'], false);
      props['label'] = item['label'] ?? '';
      props['multiple'] = variant === 'multipleSelection';
      props['value'] = item['value'] ?? ([] as string[]);
      const selected = props['value'];
      // AGenUI 多选初值允许重复，载入时归一化，后续写入严格校验。
      if (props['multiple'] && Array.isArray(selected) && selected.length <= 128) {
        props['value'] = Array.from(new Set<string>(selected as string[]));
      }
      if (A2uiBinding.path(props['value']) === undefined &&
        !A2uiChoices.valid(props['value'], node.options, props['multiple'] === true)) {
        throw new Error('Invalid selection');
      }
    }
    if (type === 'text') {
      const value = item['text'] ?? '';
      if (typeof value === 'object' && !(value instanceof A2uiIndex) && A2uiBinding.path(value) === undefined) {
        node.textFormat = new A2uiTextFormat(record(value, 'text'));
      } else { props['text'] = value; }
    }
    if (type === 'markdown') { props['content'] = item['content'] ?? ''; }
    if (type === 'icon') { props['name'] = item['name'] ?? ''; }
    if (type === 'list') { props['direction'] = item['direction'] === 'horizontal' ? 'horizontal' : 'vertical'; }
    if (type === 'divider') { props['axis'] = item['axis'] === 'vertical' ? 'vertical' : 'horizontal'; }
    if (type === 'video' || type === 'audioPlayer') {
      const url = item['url'];
      if ((typeof url !== 'string' || !url.trim()) && !(url instanceof A2uiTextFormat) && A2uiBinding.path(url) === undefined) {
        throw new Error('Expected a media URL or binding');
      }
      const description = item['description'] ?? '';
      if (typeof description !== 'string' && !(description instanceof A2uiTextFormat) && A2uiBinding.path(description) === undefined) {
        throw new Error('Expected media description text');
      }
      props['url'] = url;
      props['description'] = description;
      if (modern && type === 'video' && item['posterUrl'] !== undefined) { props['posterUrl'] = item['posterUrl']; }
    }
    if (type === 'image') {
      props['src'] = item['url'] ?? '';
      props['alt'] = item['description'] ?? '';
      if (modern) {
        style.imageFit = text(item['fit']);
        style.imageVariant = variant;
      }
      props['width'] = dimension(styles['width'], 320) ?? 96;
      props['height'] = dimension(styles['height'], 320) ?? 72;
    }
    if (type === 'button') {
      props['variant'] = variant;
      const action = record(item['action'], 'action');
      if (Object.keys(action).length !== 1) { throw new Error('Expected one button action'); }
      const request = action['functionCall'] !== undefined;
      const event = record(request ? action['functionCall'] : action['event'], 'button action');
      props['action'] = identifier(request ? event['call'] : event['name']);
      if (request) { props['request'] = true; }
      const context = request ? event['args'] : event['context'];
      if (context !== undefined) {
        node.context = record(context, 'event.context');
        if (Object.keys(node.context).length > 32) { throw new Error('Too many action arguments'); }
        for (const key of Object.keys(node.context)) {
          const arg = node.context[key];
          if (modern && (arg instanceof A2uiLiteral || Array.isArray(arg))) { continue; }
          A2uiV09.property(arg);
        }
      }
      if (modern && event['userMessage'] !== undefined) {
        const label = event['userMessage'];
        props['userMessage'] = typeof label === 'object' && A2uiBinding.path(label) === undefined ?
          new A2uiTextFormat(record(label, 'userMessage')) : label;
      }
      props['enabled'] = item['enabled'] ?? true;
      if (item['text'] !== undefined) { props['text'] = item['text']; }
    }
    if (type === 'dateTime') {
      const date = item['enableDate'] ?? false;
      const time = item['enableTime'] ?? false;
      if (typeof date !== 'boolean' || typeof time !== 'boolean' || (!date && !time) || item['value'] === undefined) {
        throw new Error('DateTimeInput needs value and a picker mode');
      }
      props['enableDate'] = date;
      props['enableTime'] = time;
      props['label'] = item['label'] ?? '';
      props['value'] = item['value'];
      if (item['min'] !== undefined) { props['min'] = item['min']; }
      if (item['max'] !== undefined) { props['max'] = item['max']; }
    }
    if (type === 'input' || type === 'checkbox' || type === 'slider') {
      props['label'] = item['label'] ?? '';
      if (item['value'] !== undefined) { props['value'] = item['value']; }
      if (type === 'input') {
        props['placeholder'] = item['placeholder'] ?? '';
        if (modern && variant === 'longText') { props['multiline'] = true; }
        if (modern && variant === 'number') { props['numeric'] = true; }
        if (variant === 'obscured') { props['obscured'] = true; }
      }
      if (type === 'slider') {
        props['min'] = item['min'] ?? 0;
        props['max'] = item['max'] ?? 100;
        if (modern && item['steps'] !== undefined) {
          const count = item['steps'];
          if (typeof count !== 'number' || !Number.isInteger(count) || count < 1 || count > 10000) {
            throw new Error('Invalid slider steps');
          }
          props['steps'] = count;
        }
      }
    }
    for (const key of Object.keys(props)) {
      if (type === 'choicePicker' && key === 'value' && Array.isArray(props[key])) { continue; }
      A2uiV09.property(props[key]);
    }
    return node;
  }
}
