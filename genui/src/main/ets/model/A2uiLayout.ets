import { A2uiIndex, A2uiLiteral } from './A2uiProfile';
import { A2uiTextFormat } from './A2uiTextFormat';
import { A2uiDateTime } from './A2uiDateTime';
import { JsonPointer, A2uiBinding } from './JsonPointer';
import { A2uiChoices } from './A2uiChoices';
import { A2uiProps, A2uiComponentNode, A2uiSurface } from './A2uiMessage';

export class A2uiGraphLimits {
  static readonly MAX_DEPTH: number = 64;
  static readonly MAX_COMPONENTS: number = 1024;
  static readonly MAX_CHILDREN: number = 128;
  static readonly MAX_RENDER_NODES: number = 4096;
}

export class A2uiRenderGuard {
  static canEnter(componentId: string, path: string[]): boolean {
    return path.length < A2uiGraphLimits.MAX_DEPTH && path.indexOf(componentId) < 0;
  }
}

export interface A2uiInstance {
  node: A2uiComponentNode;
  scope: string;
  children: A2uiInstance[];
  input?: Object;
  touched?: boolean;
  opensModal?: string;
  sharedTrigger?: boolean;
}

@ObservedV2
class RenderItem implements A2uiInstance {
  node: A2uiComponentNode;
  scope: string;
  @Trace children: A2uiInstance[];
  input?: Object;
  touched?: boolean;
  @Trace opensModal?: string;
  @Trace sharedTrigger?: boolean;

  constructor(node: A2uiComponentNode, scope: string, children: A2uiInstance[]) {
    this.node = node;
    this.scope = scope;
    this.children = children;
  }
}

/** 展开列表时父项的路径只传给当前分支，子模板可在不同列表中重复使用。 */
export class A2uiLayout {
  private count: number = 0;
  readonly pending: boolean;
  readonly roots: A2uiInstance[] = [];
  private lengths: number[] = [];
  private inputs: Map<string, A2uiInstance> = new Map();
  private buttons: Map<string, A2uiInstance> = new Map();
  private modals: Map<string, A2uiInstance> = new Map();
  private hasBoundInputs: boolean = false;

  constructor(surface: A2uiSurface) {
    this.pending = false;
    if (surface.version) {
      for (const node of surface.components.values()) {
        if (node.children.some((child: string) => !surface.components.has(child))) {
          this.pending = true;
          break;
        }
      }
    }
    for (const id of surface.rootIds) {
      this.visit(surface, id, '', [], this.roots);
    }
    if (this.modals.size > 0) { this.linkTriggers(this.roots); }
  }

  // A trigger may also be a child of the card. Match within the same screen
  // and list row. A button in the dialog content belongs to another screen.
  private linkTriggers(roots: A2uiInstance[]): void {
    const buttons = new Map<string, A2uiInstance>();
    const dialogs: A2uiInstance[] = [];
    const pending = roots.slice();
    while (pending.length > 0) {
      const item = pending.pop() as A2uiInstance;
      if (item.node.type === 'modal') {
        if (item.children.length === 2) {
          dialogs.push(item);
          this.linkTriggers([item.children[1]]);
        }
        continue;
      }
      if (item.node.type === 'button') {
        buttons.set(item.scope.length + ':' + item.scope + item.node.id, item);
      }
      pending.push(...item.children);
    }
    for (const dialog of dialogs) {
      const trigger = dialog.children[0];
      const key = trigger.scope.length + ':' + trigger.scope + trigger.node.id;
      const button = buttons.get(key);
      if (button && !button.opensModal) {
        // Both paths point to the same logical button. Either instance can
        // become the lookup entry again when a list is reconciled.
        button.opensModal = dialog.node.id;
        trigger.opensModal = dialog.node.id;
        dialog.sharedTrigger = true;
      }
    }
  }

  sameShape(other: A2uiLayout): boolean {
    return this.lengths.length === other.lengths.length &&
      this.lengths.every((size: number, index: number) => size === other.lengths[index]);
  }

  // 候选图通过全部校验后才复用旧控件。保持同一输入节点，避免更新相邻文本时丢焦点。
  reconcile(previous: A2uiLayout, reset: (scope: string) => boolean = () => false): void {
    this.reuse(this.roots, previous.roots, previous, reset);
  }

  private reuse(items: A2uiInstance[], oldItems: A2uiInstance[], previous: A2uiLayout,
    reset: (scope: string) => boolean): void {
    const siblings = new Map<string, A2uiInstance>();
    for (const old of oldItems) { siblings.set(old.scope.length + ':' + old.scope + old.node.id, old); }
    for (let i = 0; i < items.length; i++) {
      const item = items[i];
      if (item.scope && reset(item.scope)) { continue; }
      const key = item.scope.length + ':' + item.scope + item.node.id;
      const old = siblings.get(key);
      if (item.children.length) { this.reuse(item.children, old?.children ?? [], previous, reset); }
      if (old && old.node === item.node) {
        if (old.children.length !== item.children.length ||
          item.children.some((child: A2uiInstance, index: number) => child !== old.children[index])) {
          old.children = item.children;
        }
        old.opensModal = item.opensModal;
        old.sharedTrigger = item.sharedTrigger;
        items[i] = old;
        if (this.inputs.has(key)) { this.inputs.set(key, old); }
        if (this.buttons.has(key)) { this.buttons.set(key, old); }
        if (this.modals.has(key)) { this.modals.set(key, old); }
      } else {
        const field = previous.inputs.get(key) ?? previous.buttons.get(key);
        if (field && field.node === item.node) {
          item.input = field.input;
          item.touched = field.touched;
        }
      }
    }
  }

  hasReplacedRows(reset: (scope: string) => boolean): boolean {
    for (const item of this.inputs.values()) {
      if (item.scope && reset(item.scope)) { return true; }
    }
    for (const item of this.buttons.values()) {
      if (item.scope && reset(item.scope)) { return true; }
    }
    for (const item of this.modals.values()) {
      if (item.scope && reset(item.scope)) { return true; }
    }
    return false;
  }

  dependsOnData(): boolean {
    return this.hasBoundInputs || this.lengths.length > 0;
  }

  input(id: string, scope: string): A2uiInstance | undefined {
    return this.inputs.get(scope.length + ':' + scope + id);
  }

  obscuredInputs(): A2uiInstance[] {
    const result: A2uiInstance[] = [];
    for (const item of this.inputs.values()) {
      if (item.node.props.get('obscured') === true) { result.push(item); }
    }
    return result;
  }

  button(id: string, scope: string): A2uiInstance | undefined {
    return this.buttons.get(scope.length + ':' + scope + id);
  }

  modal(id: string, scope: string): A2uiInstance | undefined {
    return this.modals.get(scope.length + ':' + scope + id);
  }

  hasButton(id: string, scope: string): boolean {
    return this.button(id, scope) !== undefined;
  }

  static resolve(value: Object | undefined, data: Record<string, Object>, scope: string): Object | undefined {
    if (value instanceof A2uiLiteral) {
      const resolved: Record<string, Object> = {};
      for (const key of Object.keys(value.entries)) {
        const nested = A2uiLayout.resolve(value.entries[key], data, scope);
        if (nested !== undefined) { resolved[key] = nested; }
      }
      return resolved;
    }
    if (Array.isArray(value)) {
      return (value as Object[]).map((entry: Object) => A2uiLayout.resolve(entry, data, scope) ?? null);
    }
    if (value instanceof A2uiIndex) { return value.resolve(data, scope); }
    if (value instanceof A2uiTextFormat) { return value.render(data, scope); }
    const path = A2uiBinding.path(value);
    if (path === undefined) { return value; }
    return JsonPointer.get(data, A2uiBinding.pointer(path, scope));
  }

  static sliderAccepts(node: A2uiComponentNode, data: Record<string, Object>, scope: string,
    value: Object | undefined): boolean {
    const min = A2uiLayout.resolve(node.props.get('min'), data, scope) ?? 0;
    const max = A2uiLayout.resolve(node.props.get('max'), data, scope) ?? 100;
    const steps = node.props.get('steps');
    if (typeof steps === 'number' && typeof value === 'number' && typeof min === 'number' && typeof max === 'number') {
      const units = (value - min) * steps / (max - min);
      if (Math.abs(units - Math.round(units)) > 0.0001) { return false; }
    }
    return typeof min === 'number' && typeof max === 'number' && Number.isFinite(min) &&
      Number.isFinite(max) && max > min && Number.isFinite(max - min) &&
      (value === undefined || (typeof value === 'number' && Number.isFinite(value) && value >= min && value <= max));
  }

  static picker(node: A2uiComponentNode, data: Record<string, Object>, scope: string, local?: Object): A2uiDateTime {
    return new A2uiDateTime(node.props.get('enableDate') === true, node.props.get('enableTime') === true,
      local ?? A2uiLayout.resolve(node.props.get('value'), data, scope),
      A2uiLayout.resolve(node.props.get('min'), data, scope), A2uiLayout.resolve(node.props.get('max'), data, scope));
  }

  private visit(surface: A2uiSurface, id: string, scope: string, path: string[], result: A2uiInstance[]): void {
    if (!A2uiRenderGuard.canEnter(id, path)) { throw new Error('Invalid component path'); }
    const node = surface.components.get(id);
    if (!node) {
      if (surface.version) {
        if (++this.count > A2uiGraphLimits.MAX_RENDER_NODES) { throw new Error('Too many pending children'); }
        result.push(new RenderItem({ id, type: 'pending', children: [], props: new A2uiProps() }, scope, []));
      }
      return;
    }
    const extra = node.table ? node.table.length * node.table[0].length : (node.options?.length ?? 0);
    this.count += 1 + extra;
    if (this.count > A2uiGraphLimits.MAX_RENDER_NODES) { throw new Error('Too many rendered components'); }
    if (node.type === 'slider') {
      this.hasBoundInputs = true;
      const property = node.props.get('value');
      if (node.extension && scope) {
        const binding = A2uiBinding.path(property);
        if (binding !== undefined) {
          const target = A2uiBinding.pointer(binding, scope);
          if (target !== scope && !target.startsWith(scope + '/')) {
            throw new Error('Slider binding leaves its row on ' + id);
          }
        }
      }
      const value = A2uiLayout.resolve(property, surface.data, scope);
      if (!A2uiLayout.sliderAccepts(node, surface.data, scope, value)) {
        throw new Error('Invalid slider range or value on ' + id);
      }
    }
    if (node.type === 'dateTime') {
      this.hasBoundInputs = true;
      const picker = A2uiLayout.picker(node, surface.data, scope);
      const value = A2uiLayout.resolve(node.props.get('value'), surface.data, scope);
      if (value !== undefined && !picker.accepts(value)) { throw new Error('Date outside picker range'); }
    }
    if (node.type === 'choicePicker') {
      this.hasBoundInputs = true;
      const value = A2uiLayout.resolve(node.props.get('value'), surface.data, scope);
      if (value !== undefined && !A2uiChoices.valid(value, node.options ?? [], node.props.get('multiple') === true)) {
        throw new Error('Invalid selection');
      }
    }
    if (surface.version === '1.0') {
      for (const value of [node.style?.accessibilityLabel, node.style?.accessibilityDescription, node.style?.accessibilityHidden]) {
        if (value !== undefined) { A2uiLayout.resolve(value, surface.data, scope); }
      }
      for (const key of node.props.keys()) {
        const prop = node.props.get(key);
        if (prop instanceof A2uiIndex) { prop.resolve(surface.data, scope); }
      }
      if (node.context) {
        for (const key of Object.keys(node.context)) {
          const prop = node.context[key];
          if (prop instanceof A2uiIndex || prop instanceof A2uiLiteral || Array.isArray(prop) ||
            prop instanceof A2uiTextFormat) {
            A2uiLayout.resolve(prop, surface.data, scope);
            this.hasBoundInputs = true;
          }
        }
      }
    }
    if (scope) {
      for (const path of node.textFormat?.paths ?? []) { A2uiBinding.pointer(path, scope); }
      for (const path of node.checks?.paths ?? []) { A2uiBinding.pointer(path, scope); }
      // 相对路径在嵌套模板展开之后才有完整的长度与深度。
      for (const key of node.props.keys()) {
        const binding = A2uiBinding.path(node.props.get(key));
        if (binding !== undefined) { A2uiBinding.pointer(binding, scope); }
      }
      for (const option of node.options ?? []) {
        const binding = A2uiBinding.path(option.label);
        if (binding !== undefined) { A2uiBinding.pointer(binding, scope); }
      }
      if (node.context) {
        for (const key of Object.keys(node.context)) {
          const binding = A2uiBinding.path(node.context[key]);
          if (binding !== undefined) { A2uiBinding.pointer(binding, scope); }
        }
      }
    }
    const children: A2uiInstance[] = [];
    const next = path.concat(id);
    if (node.templatePath !== undefined) {
      if (node.children.length !== 1) { throw new Error('Expected one template component'); }
      const base = A2uiBinding.pointer(node.templatePath, scope);
      const items = JsonPointer.get(surface.data, base);
      if (items !== undefined && !Array.isArray(items)) { throw new Error('Template data must be an array'); }
      const size = Array.isArray(items) ? items.length : 0;
      if (size > A2uiGraphLimits.MAX_CHILDREN) { throw new Error('Too many list items'); }
      this.lengths.push(size);
      for (let i = 0; i < size; i++) {
        const childScope = base + '/' + i;
        JsonPointer.parts(childScope);
        this.visit(surface, node.children[0], childScope, next, children);
      }
    } else {
      for (const child of node.children) { this.visit(surface, child, scope, next, children); }
    }
    const instance = new RenderItem(node, scope, children);
    if (['choicePicker', 'tabs', 'input', 'dateTime', 'slider', 'checkbox'].includes(node.type)) {
      this.inputs.set(scope.length + ':' + scope + id, instance);
    }
    if (node.type === 'button') { this.buttons.set(scope.length + ':' + scope + id, instance); }
    if (node.type === 'modal') { this.modals.set(scope.length + ':' + scope + id, instance); }
    result.push(instance);
  }
}
