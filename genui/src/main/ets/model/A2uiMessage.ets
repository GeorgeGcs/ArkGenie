/** A2UI 消息解析、组件目录校验与 Surface 状态。 */

import { A2uiTheme } from './A2uiAppearance';
import { A2uiChoices, A2uiOption } from './A2uiChoices';
import { A2uiChecks } from './A2uiChecks';
import { A2uiTextFormat } from './A2uiTextFormat';
import { A2uiBinding, JsonPointer } from './JsonPointer';
import { A2uiProfile } from './A2uiProfile';
import { A2uiDataModel } from './A2uiDataModel';
import { A2uiStyle, A2uiV09, CatalogNode } from './A2uiV09';
import { A2uiLayout, A2uiGraphLimits } from './A2uiLayout';
export { A2uiGraphLimits, A2uiRenderGuard } from './A2uiLayout';

export enum A2uiOp {
  CREATE_SURFACE = 'createSurface',
  UPSERT_COMPONENT = 'upsertComponent',
  UPDATE_COMPONENTS = 'updateComponents',
  UPDATE_DATA = 'updateData',
  REMOVE_COMPONENT = 'removeComponent',
  REMOVE_SURFACE = 'removeSurface'
}

export enum A2uiActionType {
  PRESS = 'press',
  FUNCTION_REQUEST = 'functionRequest',
  CHANGE = 'change',
  SUBMIT = 'submit',
  CONFIRM = 'confirm',
  REJECT = 'reject'
}

export class A2uiProps {
  private values: Map<string, Object> = new Map();

  set(key: string, value: Object): void {
    this.values.set(key, value);
  }

  get(key: string): Object | undefined {
    return this.values.get(key);
  }

  keys(): string[] {
    const result: string[] = [];
    for (const key of this.values.keys()) {
      result.push(key);
    }
    return result;
  }

  static fromObject(value: Object): A2uiProps {
    const result = new A2uiProps();
    const raw = value as Record<string, Object>;
    for (const key of Object.keys(raw)) {
      result.set(key, raw[key]);
    }
    return result;
  }
}

export interface A2uiComponentNode {
  extension?: string;
  id: string;
  type: string;
  props: A2uiProps;
  children: string[];
  templatePath?: string;
  options?: A2uiOption[];
  table?: string[][];
  source?: string;
  textFormat?: A2uiTextFormat;
  checks?: A2uiChecks;
  style?: A2uiStyle;
  context?: Record<string, Object>;
}

export interface A2uiAction {
  version?: string;
  userMessage?: string;
  surfaceId: string;
  type: A2uiActionType | string;
  componentId: string;
  name?: string;
  value?: Object;
  scope?: string;
  context?: Record<string, Object>;
}

export interface A2uiMessage {
  version?: string;
  catalogCommand?: boolean;
  remove?: boolean;
  sendDataModel?: boolean;
  op: A2uiOp;
  surfaceId: string;
  component?: A2uiComponentNode;
  components?: A2uiComponentNode[];
  componentId?: string;
  data?: Record<string, Object>;
  path?: string;
  value?: Object;
  action?: A2uiAction;
}

export interface A2uiSurface {
  version?: string;
  sendDataModel?: boolean;
  id: string;
  rootIds: string[];
  components: Map<string, A2uiComponentNode>;
  data: Record<string, Object>;
  rootId?: string;
  revision?: number;
  layout?: A2uiLayout;
}

export interface A2uiValidationResult {
  unchanged?: boolean;
  valid: boolean;
  errors: string[];
}

/** A leaf receives only its declared properties, resolved for this list row. */
export interface A2uiComponentContext {
  theme?: A2uiTheme;
  surfaceId: string;
  componentId: string;
  scope: string;
  props: Record<string, Object>;
}

export class A2uiComponentBuilder {
  builder?: WrappedBuilder<[A2uiComponentContext]>;
}

const BUILTINS: string[] = [
  'text', 'markdown', 'button', 'buttonGroup', 'card', 'column', 'row',
  'input', 'list', 'divider', 'progress', 'badge', 'image', 'spacer',
  'datePicker', 'dateTime', 'confirm', 'checkbox', 'icon', 'slider', 'choicePicker', 'tabs', 'table', 'modal', 'grid', 'video', 'audioPlayer'
];

/** 组件目录：白名单、扩展注册和属性级校验规则。 */
export class ComponentCatalog {
  readonly profile: A2uiProfile;
  formatText: boolean;
  private builders: Map<string, A2uiComponentBuilder> = new Map();
  private aliases: Map<string, string> = new Map();
  private propRules: Map<string, string[]> = new Map();

  constructor(version: string = 'v0.9', catalogId: string = '') {
    this.profile = new A2uiProfile(version, catalogId);
    this.formatText = this.profile.modern;
    for (const type of BUILTINS) {
      this.builders.set(type, new A2uiComponentBuilder());
    }
    this.propRules.set('text', ['text', 'content', 'color', 'fontSize', 'bold']);
    this.propRules.set('markdown', ['text', 'content']);
    this.propRules.set('button', ['text', 'label', 'action', 'variant', 'enabled', 'request']);
    this.propRules.set('buttonGroup', ['direction', 'gap']);
    this.propRules.set('card', ['title', 'subtitle', 'elevated']);
    this.propRules.set('input', ['placeholder', 'value', 'multiline', 'label', 'obscured']);
    this.propRules.set('list', ['items', 'emptyText', 'direction']);
    this.propRules.set('tabs', ['value']);
    this.propRules.set('choicePicker', ['value', 'multiple', 'label']);
    this.propRules.set('checkbox', ['label', 'value']);
    this.propRules.set('slider', ['label', 'value', 'min', 'max']);
    this.propRules.set('icon', ['name']);
    this.propRules.set('divider', ['axis']);
    this.propRules.set('progress', ['value', 'label']);
    this.propRules.set('badge', ['text', 'color']);
    this.propRules.set('grid', ['title', 'description']);
    this.propRules.set('video', ['url', 'description']);
    this.propRules.set('audioPlayer', ['url', 'description']);
    this.propRules.set('image', ['src', 'alt', 'width', 'height']);
    this.propRules.set('dateTime', ['value', 'min', 'max', 'enableDate', 'enableTime', 'label']);
    this.propRules.set('datePicker', ['value', 'min', 'max']);
    this.propRules.set('confirm', ['title', 'message', 'confirmText', 'cancelText']);
    if (this.profile.modern) {
      this.propRules.get('button')?.push('userMessage');
      this.propRules.get('input')?.push('numeric');
      this.propRules.get('video')?.push('posterUrl');
      this.propRules.get('slider')?.push('steps');
    }
  }

  register(type: string, builder: A2uiComponentBuilder, allowedProps: string[] = []): void {
    if (this.isBuiltin(type) || A2uiV09.componentNames().includes(type) ||
      !/^[A-Za-z][A-Za-z0-9_.-]{0,63}$/.test(type) || ['constructor', 'prototype'].includes(type)) {
      throw new Error('Invalid or reserved A2UI component type');
    }
    if (allowedProps.length > 64 || allowedProps.some((key: string) =>
      !/^[A-Za-z][A-Za-z0-9_-]{0,63}$/.test(key) ||
      ['constructor', 'prototype', 'id', 'component', 'styles', 'children', 'child', 'checks', 'action'].includes(key))) {
      throw new Error('Invalid or reserved component property');
    }
    this.aliases.delete(type);
    this.builders.set(type, builder);
    this.propRules.set(type, allowedProps.slice());
  }

  // Adapted from A2UIRender CustomComponentFactory (Huawei Device Co., Ltd., Apache-2.0).
  // Keep the builder map local to a catalog and require an explicit property list.
  registerComponent(type: string, builder: WrappedBuilder<[A2uiComponentContext]>, allowedProps: string[]): void {
    const entry = new A2uiComponentBuilder();
    entry.builder = builder;
    this.register(type, entry, allowedProps);
  }

  /** Explicit bindings for the A2UI Explorer's native-grid extensions. */
  registerGrid(name: string = 'CustomGrid'): void {
    this.register(name, new A2uiComponentBuilder(), this.allowedProps('grid'));
    this.aliases.set(name, 'grid');
  }

  registerSlider(name: string = 'CustomSlider'): void {
    this.register(name, new A2uiComponentBuilder(), this.allowedProps('slider'));
    this.aliases.set(name, 'slider');
  }

  extensionType(name: string): string | undefined {
    return this.aliases.get(name) ?? (this.builders.get(name)?.builder ? name : undefined);
  }

  customNames(): string[] {
    const result: string[] = [];
    for (const name of this.builders.keys()) {
      if (this.extensionType(name)) { result.push(name); }
    }
    return result;
  }

  unregister(type: string): void {
    if (!this.isBuiltin(type)) {
      this.aliases.delete(type);
      this.builders.delete(type);
      this.propRules.delete(type);
    }
  }

  has(type: string): boolean {
    return this.builders.has(type);
  }

  getBuilder(type: string): A2uiComponentBuilder | undefined {
    return this.builders.get(type);
  }

  isBuiltin(type: string): boolean {
    return BUILTINS.includes(type);
  }

  allowedProps(type: string): string[] {
    return this.propRules.get(type)?.slice() ?? [];
  }
}

/** 解析操作消息，结构错误抛出 Error。 */
export class A2uiParser {
  static parse(input: string, catalog?: ComponentCatalog): A2uiMessage[] {
    let value: Object;
    try {
      value = JSON.parse(input) as Object;
    } catch (e) {
      throw new Error(`Invalid A2UI JSON: ${e}`);
    }
    return A2uiParser.parseValue(value, catalog);
  }

  static parseValue(value: Object, catalog?: ComponentCatalog): A2uiMessage[] {
    const raw: Object[] = Array.isArray(value) ? value as Object[] : [value];
    if (raw.length > 1024) { throw new Error('Too many A2UI messages'); }
    const result: A2uiMessage[] = [];
    for (const item of raw) {
      result.push(A2uiParser.toMessage(item, catalog));
    }
    return result;
  }

  private static toMessage(value: Object, catalog?: ComponentCatalog): A2uiMessage {
    if (value === null || typeof value !== 'object' || Array.isArray(value)) { throw new Error('Expected an A2UI message'); }
    const item = value as Record<string, Object>;
    if (item['op'] === undefined) {
      const profile = catalog?.profile ?? new A2uiProfile();
      const command = A2uiV09.decode(item, (name: string) => catalog?.extensionType(name), profile);
      const result: A2uiMessage = { version: profile.version, catalogCommand: true, surfaceId: command.surfaceId,
        op: A2uiOp.CREATE_SURFACE };
      if (command.name === 'createSurface' && profile.strict) {
        result.data = command.data;
        result.sendDataModel = command.sendDataModel;
      }
      if (command.nodes) {
        if (command.name === 'updateComponents') { result.op = A2uiOp.UPDATE_COMPONENTS; }
        result.components = command.nodes?.map((node: CatalogNode): A2uiComponentNode => {
          return { id: node.id, type: node.type, extension: node.extension, children: node.children, props: A2uiProps.fromObject(node.props),
            source: node.source, style: node.style, templatePath: node.templatePath, context: node.context,
            table: node.table, options: node.options, textFormat: node.textFormat, checks: node.checks };
        });
      } else if (command.name === 'updateDataModel') {
        result.op = A2uiOp.UPDATE_DATA;
        result.path = command.path;
        result.value = command.value;
        if (command.remove) { result.remove = true; }
      } else if (command.name === 'deleteSurface') { result.op = A2uiOp.REMOVE_SURFACE; }
      return result;
    }
    if (catalog?.profile.strict) { throw new Error('Expected a versioned A2UI command'); }
    if (A2uiV09.commands().some((key: string) =>
      item[key] !== undefined)) { throw new Error('Ambiguous A2UI message'); }
    const op = item['op'];
    const surfaceId = item['surfaceId'];
    if (typeof surfaceId !== 'string' || typeof op !== 'string' || surfaceId.length === 0 || op.length === 0) {
      throw new Error('A2UI message requires op and surfaceId');
    }
    const message: A2uiMessage = {
      version: item['version'] === undefined ? undefined : String(item['version']),
      op: op as A2uiOp,
      surfaceId: surfaceId
    };
    if (item['component'] !== undefined) {
      message.component = A2uiParser.toComponent(item['component'] as Object);
    }
    if (item['componentId'] !== undefined) {
      message.componentId = String(item['componentId']);
    }
    if (item['data'] !== undefined) {
      message.data = item['data'] as Record<string, Object>;
    }
    if (item['path'] !== undefined) {
      if (typeof item['path'] !== 'string') { throw new Error('Data path must be a string'); }
      message.path = item['path'] as string;
    }
    if (item['value'] !== undefined) { message.value = item['value']; }
    if (item['action'] !== undefined) {
      message.action = item['action'] as A2uiAction;
    }
    return message;
  }

  private static toComponent(value: Object): A2uiComponentNode {
    const item = value as Record<string, Object>;
    const id = item['id'];
    const type = item['type'];
    if (typeof id !== 'string' || typeof type !== 'string' || id.length === 0 || type.length === 0) {
      throw new Error('A2UI component requires id and type');
    }
    const rawChildren = item['children'];
    if (rawChildren !== undefined && (!Array.isArray(rawChildren) ||
      (rawChildren as Object[]).some((child: Object) => typeof child !== 'string'))) {
      throw new Error('Expected an array of child IDs');
    }
    const children: string[] = rawChildren === undefined ? [] : rawChildren as string[];
    let props: A2uiProps;
    if (item['props'] === undefined) {
      props = new A2uiProps();
    } else {
      const rawProps = item['props'];
      if (rawProps === null || typeof rawProps !== 'object' || Array.isArray(rawProps)) {
        throw new Error('Expected component properties');
      }
      A2uiDataModel.validate(rawProps);
      props = A2uiProps.fromObject(rawProps);
    }
    return { id, type, props, children };
  }
}

export class A2uiValidator {
  static validate(message: A2uiMessage, catalog: ComponentCatalog): A2uiValidationResult {
    const errors: string[] = [];
    if (message.catalogCommand && message.version !== catalog.profile.version) {
      errors.push('A2UI version does not match this catalog');
    }
    if (message.surfaceId.trim().length === 0) {
      errors.push('surfaceId is required');
    }
    const operations: A2uiOp[] = [A2uiOp.CREATE_SURFACE, A2uiOp.UPSERT_COMPONENT, A2uiOp.UPDATE_COMPONENTS,
      A2uiOp.UPDATE_DATA, A2uiOp.REMOVE_COMPONENT, A2uiOp.REMOVE_SURFACE];
    if (operations.indexOf(message.op) < 0) {
      errors.push(`unsupported operation: ${message.op}`);
    }
    if (message.op === A2uiOp.UPSERT_COMPONENT) {
      if (!message.component) {
        errors.push('upsertComponent requires component');
      } else {
        A2uiValidator.validateComponent(message.component, catalog, errors);
      }
    }
    if (message.op === A2uiOp.UPDATE_COMPONENTS ||
      (message.op === A2uiOp.CREATE_SURFACE && message.components !== undefined)) {
      const nodes = message.components ?? [];
      if (nodes.length === 0 || nodes.length > A2uiGraphLimits.MAX_COMPONENTS) {
        errors.push('Invalid component batch size');
      } else {
        const ids: Set<string> = new Set();
        for (const node of nodes) {
          if (ids.has(node.id)) { errors.push('Duplicate component id: ' + node.id); break; }
          ids.add(node.id);
          A2uiValidator.validateComponent(node, catalog, errors, true);
          if (errors.length > 0) { break; }
        }
      }
    }
    if (message.op === A2uiOp.REMOVE_COMPONENT && (!message.componentId || message.componentId.length === 0)) {
      errors.push('removeComponent requires componentId');
    }
    return { valid: errors.length === 0, errors };
  }

  /** 在候选图上做拓扑排序，避免校验本身递归溢出，并覆盖无根的孤立环。 */
  static validateGraph(components: Map<string, A2uiComponentNode>): A2uiValidationResult {
    if (components.size > A2uiGraphLimits.MAX_COMPONENTS) {
      return { valid: false, errors: [`surface exceeds maximum component count ${A2uiGraphLimits.MAX_COMPONENTS}`] };
    }
    const incoming: Map<string, number> = new Map();
    const depths: Map<string, number> = new Map();
    const paths: Map<string, number> = new Map();
    for (const id of components.keys()) {
      incoming.set(id, 0);
      depths.set(id, 1);
      paths.set(id, 0);
    }
    for (const node of components.values()) {
      const errors: string[] = [];
      A2uiValidator.validateChildren(node, errors);
      if (errors.length > 0) {
        return { valid: false, errors };
      }
      for (const childId of node.children) {
        // 尚未到达的组件允许前向引用；补齐时重新校验整个候选图。
        if (components.has(childId)) {
          incoming.set(childId, (incoming.get(childId) ?? 0) + 1);
        }
      }
    }
    const ready: string[] = [];
    for (const id of components.keys()) {
      if (incoming.get(id) === 0) {
        ready.push(id);
        paths.set(id, 1);
      }
    }
    let cursor: number = 0;
    let maxDepth: number = 0;
    let renderNodes: number = 0;
    while (cursor < ready.length) {
      const id = ready[cursor++];
      const pathCount = paths.get(id) ?? 0;
      renderNodes += pathCount;
      if (renderNodes > A2uiGraphLimits.MAX_RENDER_NODES) {
        return { valid: false, errors: [`component graph exceeds maximum render node count ${A2uiGraphLimits.MAX_RENDER_NODES}`] };
      }
      const depth = depths.get(id) ?? 1;
      maxDepth = Math.max(maxDepth, depth);
      const node = components.get(id);
      if (node === undefined) {
        continue;
      }
      for (const childId of node.children) {
        if (!components.has(childId)) {
          continue;
        }
        // 共享节点会沿每条根路径重复渲染；饱和计数防止小型 DAG 指数展开。
        paths.set(childId, Math.min(A2uiGraphLimits.MAX_RENDER_NODES + 1,
          (paths.get(childId) ?? 0) + pathCount));
        depths.set(childId, Math.max(depths.get(childId) ?? 1, depth + 1));
        const remaining = (incoming.get(childId) ?? 0) - 1;
        incoming.set(childId, remaining);
        if (remaining === 0) {
          ready.push(childId);
        }
      }
    }
    if (cursor !== components.size) {
      return { valid: false, errors: ['component graph contains a cycle'] };
    }
    if (maxDepth > A2uiGraphLimits.MAX_DEPTH) {
      return { valid: false, errors: [`component graph exceeds maximum depth ${A2uiGraphLimits.MAX_DEPTH}`] };
    }
    return { valid: true, errors: [] };
  }

  private static validateComponent(component: A2uiComponentNode, catalog: ComponentCatalog, errors: string[],
    scoped: boolean = false): void {
    if (component.id.trim().length === 0) {
      errors.push('component id is required');
    }
    if (component.extension && (!scoped || catalog.extensionType(component.extension) !== component.type)) {
      errors.push('Unregistered extension on ' + component.id);
      return;
    }
    if (component.type === 'grid' && (!component.extension || component.children.length < 1 ||
      component.children.length > 4 || component.templatePath !== undefined)) {
      errors.push('Grid requires registration and one to four child IDs');
      return;
    }
    if (['audioPlayer', 'video'].includes(component.type) &&
      (!scoped || component.children.length || component.templatePath !== undefined || component.props.get('url') === undefined)) {
      errors.push('Media components require a catalog URL and no children');
      return;
    }
    if (component.type === 'dateTime' && !scoped) {
      errors.push('DateTimeInput requires a catalog component');
      return;
    }
    if (!catalog.has(component.type)) {
      errors.push(`component type is not allowed: ${component.type}`);
      return;
    }
    if ((component.type === 'table' && !component.table) ||
      ((component.type === 'choicePicker' || component.type === 'tabs') && !component.options)) {
      errors.push('Missing catalog data for ' + component.type);
      return;
    }
    const allowed = catalog.allowedProps(component.type);
    const custom = !catalog.isBuiltin(component.type);
    if (component.type === 'modal' && (!scoped || component.children.length !== 2 ||
      component.children[0] === component.children[1] || component.templatePath !== undefined)) {
      errors.push('Modal requires distinct trigger and content components');
    }
    if (custom && (component.children.length > 0 || component.templatePath !== undefined ||
      (scoped && !catalog.getBuilder(component.type)?.builder))) {
      errors.push('Expected a registered leaf component');
    }
    for (const key of component.props.keys()) {
      try {
        const value = component.props.get(key);
        if (component.type === 'choicePicker' && key === 'value' && value !== undefined &&
          A2uiBinding.path(value) === undefined) {
          if (!A2uiChoices.valid(value, component.options ?? [], component.props.get('multiple') === true)) {
            errors.push('Invalid selection');
          }
        } else if ((scoped || custom) && value !== undefined) { A2uiV09.property(value); }
        else { A2uiBinding.validate(value); }
      } catch (e) { errors.push((e as Error).message); }
    }
    if (allowed.length > 0 || custom || component.type === 'modal') {
      for (const key of component.props.keys()) {
        if (allowed.indexOf(key) < 0) {
          errors.push(`property ${key} is not allowed on ${component.type}`);
        }
      }
    }
    A2uiValidator.validateChildren(component, errors);
  }

  private static validateChildren(component: A2uiComponentNode, errors: string[]): void {
    if (component.children.length > A2uiGraphLimits.MAX_CHILDREN) {
      errors.push(`component ${component.id} exceeds maximum child count ${A2uiGraphLimits.MAX_CHILDREN}`);
      return;
    }
    const childIds: Set<string> = new Set();
    for (const child of component.children) {
      if (child.trim().length === 0) {
        errors.push(`component ${component.id} contains an empty child id`);
      }
      if (childIds.has(child)) {
        errors.push(`component ${component.id} contains duplicate child id ${child}`);
      }
      childIds.add(child);
    }
  }
}

/** Surface 状态容器，用于把增量 A2UI 操作应用成可渲染的状态。 */
export class A2uiSurfaceStore {
  private surfaces: Map<string, A2uiSurface> = new Map();
  private catalog: ComponentCatalog;
  private revision: number = 0;

  constructor(catalog: ComponentCatalog = new ComponentCatalog()) {
    this.catalog = catalog;
  }

  apply(message: A2uiMessage, editingScope: string = ''): A2uiValidationResult {
    const validation = A2uiValidator.validate(message, this.catalog);
    if (!validation.valid) {
      return validation;
    }
    const strict = message.catalogCommand && this.catalog.profile.strict;
    const existing = this.surfaces.get(message.surfaceId);
    if (strict && !existing && message.op !== A2uiOp.CREATE_SURFACE && message.op !== A2uiOp.REMOVE_SURFACE) {
      return { valid: false, errors: ['Expected createSurface before update'] };
    }
    if (message.op === A2uiOp.CREATE_SURFACE) {
      if (strict && existing) { return { valid: false, errors: ['Surface already exists'] }; }
      let data: Record<string, Object>;
      const initial: Record<string, Object> = message.data === undefined ? {} : message.data;
      try { data = A2uiDataModel.object(initial); }
      catch (e) { return { valid: false, errors: [(e as Error).message] }; }
      const created: A2uiSurface = {
        id: message.surfaceId,
        rootId: message.catalogCommand ? 'root' : undefined,
        rootIds: [], components: new Map<string, A2uiComponentNode>(), data
      };
      if (strict) {
        created.version = message.version;
        created.sendDataModel = message.sendDataModel === true;
      }
      if (message.components) {
        for (const node of message.components) { created.components.set(node.id, node); }
        const graph = A2uiValidator.validateGraph(created.components);
        if (!graph.valid) { return graph; }
        this.recomputeRoots(created);
        try { created.layout = new A2uiLayout(created); }
        catch (e) { return { valid: false, errors: [(e as Error).message] }; }
      }
      created.revision = ++this.revision;
      this.surfaces.set(message.surfaceId, created);
      return validation;
    }
    if (message.op === A2uiOp.REMOVE_SURFACE) {
      if (!existing && strict) { return { valid: true, errors: [], unchanged: true }; }
      this.surfaces.delete(message.surfaceId);
      return validation;
    }
    const surface: A2uiSurface = this.surfaces.get(message.surfaceId) ?? {
      id: message.surfaceId,
      rootId: message.catalogCommand ? 'root' : undefined,
      rootIds: [],
      components: new Map<string, A2uiComponentNode>(),
      data: {}
    };
    if (message.op === A2uiOp.UPDATE_DATA) {
      try {
        let data: Record<string, Object>;
        if (strict && message.remove) {
          data = A2uiDataModel.remove(surface.data, message.path ?? '');
        } else if (message.catalogCommand && !strict && message.path === '' && message.value !== undefined) {
          data = A2uiDataModel.mergeRoot(surface.data, message.value);
        } else {
          data = A2uiDataModel.update(surface.data, message.data, message.path, message.value);
        }
        if (strict && JSON.stringify(data) === JSON.stringify(surface.data)) {
          return { valid: true, errors: [], unchanged: true };
        }
        if (surface.layout?.dependsOnData()) {
          const layout = new A2uiLayout({ id: surface.id, version: surface.version,
            components: surface.components, rootIds: surface.rootIds, data });
          const reset = (scope: string): boolean => scope !== editingScope && this.replacesRow(message, scope);
          if (!surface.layout.sameShape(layout) || surface.layout.hasReplacedRows(reset)) {
            layout.reconcile(surface.layout, reset);
            surface.layout = layout;
            surface.revision = ++this.revision;
          }
        }
        surface.data = data;
      }
      catch (e) { return { valid: false, errors: [(e as Error).message] }; }
      this.surfaces.set(message.surfaceId, surface);
      return validation;
    }
    // 先构造候选图；拒绝操作不能改变已有 components、rootIds 或创建空 Surface。
    const components: Map<string, A2uiComponentNode> = new Map();
    for (const node of surface.components.values()) {
      components.set(node.id, node);
    }
    if (message.op === A2uiOp.UPSERT_COMPONENT && message.component) {
      components.set(message.component.id, message.component);
    } else if (message.op === A2uiOp.UPDATE_COMPONENTS && message.components) {
      let changed = false;
      for (const component of message.components) {
        if (strict && component.source && components.get(component.id)?.source === component.source) { continue; }
        components.set(component.id, component);
        changed = true;
      }
      if (!changed) { return { valid: true, errors: [], unchanged: true }; }
    } else if (message.op === A2uiOp.REMOVE_COMPONENT && message.componentId) {
      components.delete(message.componentId);
    }
    const graphValidation = A2uiValidator.validateGraph(components);
    if (!graphValidation.valid) {
      return graphValidation;
    }
    const rootId = message.op === A2uiOp.UPDATE_COMPONENTS ? 'root' : surface.rootId;
    const candidate: A2uiSurface = { id: surface.id, version: surface.version, components, data: surface.data, rootIds: [], rootId };
    this.recomputeRoots(candidate);
    if (rootId !== undefined) {
      try { candidate.layout = new A2uiLayout(candidate); }
      catch (e) { return { valid: false, errors: [(e as Error).message] }; }
      if (surface.layout) { candidate.layout.reconcile(surface.layout); }
    }
    surface.components = components;
    surface.rootId = rootId;
    surface.rootIds = candidate.rootIds;
    surface.layout = candidate.layout;
    surface.revision = ++this.revision;
    this.surfaces.set(message.surfaceId, surface);
    return validation;
  }

  applyJson(input: string): A2uiValidationResult[] {
    try {
      const messages = A2uiParser.parse(input, this.catalog);
      return messages.map((message: A2uiMessage) => this.apply(message));
    } catch (e) {
      return [{ valid: false, errors: [`A2UI parse error: ${e}`] }];
    }
  }

  get(surfaceId: string): A2uiSurface | undefined {
    return this.surfaces.get(surfaceId);
  }

  resolve(surfaceId: string, componentId: string, property: string, scope: string = ''): Object | undefined {
    const surface = this.surfaces.get(surfaceId);
    const node = surface?.components.get(componentId);
    if (property === 'text' && surface && node?.textFormat) { return node.textFormat.render(surface.data, scope); }
    if (property === 'value') {
      const input = surface?.layout?.input(componentId, scope)?.input;
      if (input !== undefined) { return input; }
    }
    return surface && node ? A2uiLayout.resolve(node.props.get(property), surface.data, scope) : undefined;
  }

  all(): A2uiSurface[] {
    const result: A2uiSurface[] = [];
    for (const surface of this.surfaces.values()) {
      result.push(surface);
    }
    return result;
  }

  private replacesRow(message: A2uiMessage, scope: string): boolean {
    if (message.path !== undefined && (message.path || !message.catalogCommand || this.catalog.profile.strict)) {
      return scope === message.path || scope.startsWith(message.path + '/');
    }
    // v0.9 的根更新递归合并对象，但整组替换数组。相同下标可能已经指向另一行。
    if (message.value !== undefined) { return JsonPointer.get(message.value, scope) !== undefined; }
    return message.data !== undefined && Object.keys(message.data).includes(JsonPointer.parts(scope)[0]);
  }

  private recomputeRoots(surface: A2uiSurface): void {
    if (surface.rootId !== undefined) {
      surface.rootIds = surface.components.has(surface.rootId) ? [surface.rootId] : [];
      return;
    }
    const childIds: Set<string> = new Set();
    for (const component of surface.components.values()) {
      for (const childId of component.children) {
        childIds.add(childId);
      }
    }
    surface.rootIds = [];
    for (const id of surface.components.keys()) {
      if (!childIds.has(id)) {
        surface.rootIds.push(id);
      }
    }
  }
}
