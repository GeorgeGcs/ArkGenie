/** A2UI 消息解析、组件目录校验与 Surface 状态。 */

import { A2uiBinding } from './JsonPointer';
import { A2uiDataModel } from './A2uiDataModel';

export enum A2uiOp {
  CREATE_SURFACE = 'createSurface',
  UPSERT_COMPONENT = 'upsertComponent',
  UPDATE_DATA = 'updateData',
  REMOVE_COMPONENT = 'removeComponent',
  REMOVE_SURFACE = 'removeSurface'
}

export enum A2uiActionType {
  PRESS = 'press',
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
  id: string;
  type: string;
  props: A2uiProps;
  children: string[];
}

export interface A2uiAction {
  surfaceId: string;
  type: A2uiActionType | string;
  componentId: string;
  name?: string;
  value?: Object;
}

export interface A2uiMessage {
  version?: string;
  op: A2uiOp;
  surfaceId: string;
  component?: A2uiComponentNode;
  componentId?: string;
  data?: Record<string, Object>;
  path?: string;
  value?: Object;
  action?: A2uiAction;
}

export interface A2uiSurface {
  id: string;
  rootIds: string[];
  components: Map<string, A2uiComponentNode>;
  data: Record<string, Object>;
}

export interface A2uiValidationResult {
  valid: boolean;
  errors: string[];
}

/** 根节点计为第 1 层；限制适用于整个 Surface，包括不可达的组件。 */
export class A2uiGraphLimits {
  static readonly MAX_DEPTH: number = 64;
  static readonly MAX_COMPONENTS: number = 1024;
  static readonly MAX_CHILDREN: number = 128;
  static readonly MAX_RENDER_NODES: number = 4096;
}

/** 渲染器的第二道防线：path 只包含当前分支的祖先，不禁止 DAG 共享子节点。 */
export class A2uiRenderGuard {
  static canEnter(componentId: string, path: string[]): boolean {
    return path.length < A2uiGraphLimits.MAX_DEPTH && path.indexOf(componentId) < 0;
  }
}

export class A2uiComponentBuilder {
}

/** 组件目录：白名单、扩展注册和属性级校验规则。 */
export class ComponentCatalog {
  private builders: Map<string, A2uiComponentBuilder> = new Map();
  private propRules: Map<string, string[]> = new Map();

  constructor() {
    const builtins: string[] = [
      'text', 'markdown', 'button', 'buttonGroup', 'card', 'column', 'row',
      'input', 'list', 'divider', 'progress', 'badge', 'image', 'spacer',
      'datePicker', 'confirm'
    ];
    for (const type of builtins) {
      this.builders.set(type, new A2uiComponentBuilder());
    }
    this.propRules.set('text', ['text', 'content', 'color', 'fontSize', 'bold']);
    this.propRules.set('markdown', ['text', 'content']);
    this.propRules.set('button', ['text', 'label', 'action', 'variant', 'enabled']);
    this.propRules.set('buttonGroup', ['direction', 'gap']);
    this.propRules.set('card', ['title', 'subtitle', 'elevated']);
    this.propRules.set('input', ['placeholder', 'value', 'multiline', 'label']);
    this.propRules.set('list', ['items', 'emptyText']);
    this.propRules.set('progress', ['value', 'label']);
    this.propRules.set('badge', ['text', 'color']);
    this.propRules.set('image', ['src', 'alt', 'width', 'height']);
    this.propRules.set('datePicker', ['value', 'min', 'max']);
    this.propRules.set('confirm', ['title', 'message', 'confirmText', 'cancelText']);
  }

  register(type: string, builder: A2uiComponentBuilder, allowedProps: string[] = []): void {
    if (type.trim().length === 0) {
      throw new Error('A2UI component type cannot be empty');
    }
    this.builders.set(type, builder);
    if (allowedProps.length > 0) {
      this.propRules.set(type, allowedProps);
    }
  }

  unregister(type: string): void {
    if (!this.isBuiltin(type)) {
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
    return ['text', 'markdown', 'button', 'buttonGroup', 'card', 'column', 'row',
      'input', 'list', 'divider', 'progress', 'badge', 'image', 'spacer',
      'datePicker', 'confirm'].indexOf(type) >= 0;
  }

  allowedProps(type: string): string[] {
    return this.propRules.get(type) ?? [];
  }
}

/** 解析操作消息，结构错误抛出 Error。 */
export class A2uiParser {
  static parse(input: string): A2uiMessage[] {
    let value: Object;
    try {
      value = JSON.parse(input) as Object;
    } catch (e) {
      throw new Error(`Invalid A2UI JSON: ${e}`);
    }
    return A2uiParser.parseValue(value);
  }

  static parseValue(value: Object): A2uiMessage[] {
    const raw: Object[] = Array.isArray(value) ? value as Object[] : [value];
    const result: A2uiMessage[] = [];
    for (const item of raw) {
      result.push(A2uiParser.toMessage(item));
    }
    return result;
  }

  private static toMessage(value: Object): A2uiMessage {
    const item = value as Record<string, Object>;
    const op = String(item['op'] ?? '');
    const surfaceId = String(item['surfaceId'] ?? '');
    if (surfaceId.length === 0 || op.length === 0) {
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
    const id = String(item['id'] ?? '');
    const type = String(item['type'] ?? '');
    if (id.length === 0 || type.length === 0) {
      throw new Error('A2UI component requires id and type');
    }
    const rawChildren = item['children'];
    const children: string[] = rawChildren === undefined ? [] : (rawChildren as Object[]).map((v: Object) => String(v));
    let props: A2uiProps;
    if (item['props'] === undefined) {
      props = new A2uiProps();
    } else {
      props = A2uiProps.fromObject(item['props'] as Object);
    }
    return { id, type, props, children };
  }
}

export class A2uiValidator {
  static validate(message: A2uiMessage, catalog: ComponentCatalog): A2uiValidationResult {
    const errors: string[] = [];
    if (message.surfaceId.trim().length === 0) {
      errors.push('surfaceId is required');
    }
    const operations: A2uiOp[] = [A2uiOp.CREATE_SURFACE, A2uiOp.UPSERT_COMPONENT,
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

  private static validateComponent(component: A2uiComponentNode, catalog: ComponentCatalog, errors: string[]): void {
    if (component.id.trim().length === 0) {
      errors.push('component id is required');
    }
    if (!catalog.has(component.type)) {
      errors.push(`component type is not allowed: ${component.type}`);
      return;
    }
    const allowed = catalog.allowedProps(component.type);
    for (const key of component.props.keys()) {
      try { A2uiBinding.validate(component.props.get(key)); } catch (e) { errors.push((e as Error).message); }
    }
    if (allowed.length > 0) {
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

  constructor(catalog: ComponentCatalog = new ComponentCatalog()) {
    this.catalog = catalog;
  }

  apply(message: A2uiMessage): A2uiValidationResult {
    const validation = A2uiValidator.validate(message, this.catalog);
    if (!validation.valid) {
      return validation;
    }
    if (message.op === A2uiOp.CREATE_SURFACE) {
      let data: Record<string, Object>;
      const initial: Record<string, Object> = message.data === undefined ? {} : message.data;
      try { data = A2uiDataModel.object(initial); }
      catch (e) { return { valid: false, errors: [(e as Error).message] }; }
      this.surfaces.set(message.surfaceId, {
        id: message.surfaceId,
        rootIds: [],
        components: new Map(),
        data
      });
      return validation;
    }
    if (message.op === A2uiOp.REMOVE_SURFACE) {
      this.surfaces.delete(message.surfaceId);
      return validation;
    }
    const surface: A2uiSurface = this.surfaces.get(message.surfaceId) ?? {
      id: message.surfaceId,
      rootIds: [],
      components: new Map<string, A2uiComponentNode>(),
      data: {}
    };
    if (message.op === A2uiOp.UPDATE_DATA) {
      try { surface.data = A2uiDataModel.update(surface.data, message.data, message.path, message.value); }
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
    } else if (message.op === A2uiOp.REMOVE_COMPONENT && message.componentId) {
      components.delete(message.componentId);
    }
    const graphValidation = A2uiValidator.validateGraph(components);
    if (!graphValidation.valid) {
      return graphValidation;
    }
    if (message.op === A2uiOp.UPSERT_COMPONENT || message.op === A2uiOp.REMOVE_COMPONENT) {
      surface.components = components;
      this.recomputeRoots(surface);
    }
    this.surfaces.set(message.surfaceId, surface);
    return validation;
  }

  applyJson(input: string): A2uiValidationResult[] {
    try {
      const messages = A2uiParser.parse(input);
      return messages.map((message: A2uiMessage) => this.apply(message));
    } catch (e) {
      return [{ valid: false, errors: [`A2UI parse error: ${e}`] }];
    }
  }

  get(surfaceId: string): A2uiSurface | undefined {
    return this.surfaces.get(surfaceId);
  }

  resolve(surfaceId: string, componentId: string, property: string): Object | undefined {
    const surface = this.surfaces.get(surfaceId);
    const node = surface?.components.get(componentId);
    return surface && node ? A2uiBinding.resolve(node.props.get(property), surface.data) : undefined;
  }

  all(): A2uiSurface[] {
    const result: A2uiSurface[] = [];
    for (const surface of this.surfaces.values()) {
      result.push(surface);
    }
    return result;
  }

  private recomputeRoots(surface: A2uiSurface): void {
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
