import { JsonPointer, A2uiBinding } from './JsonPointer';
import { A2uiChoices } from './A2uiChoices';
import { A2uiV09 } from './A2uiV09';
import type { A2uiComponentNode, A2uiSurface } from './A2uiMessage';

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
}

/** 展开列表时父项的路径只传给当前分支，子模板可在不同列表中重复使用。 */
export class A2uiLayout {
  private count: number = 0;
  readonly roots: A2uiInstance[] = [];
  private lengths: number[] = [];
  private inputs: Map<string, A2uiInstance> = new Map();
  private buttons: Set<string> = new Set();
  private hasChoices: boolean = false;

  constructor(surface: A2uiSurface) {
    for (const id of surface.rootIds) {
      this.visit(surface, id, '', [], this.roots);
    }
  }

  sameShape(other: A2uiLayout): boolean {
    return this.lengths.length === other.lengths.length &&
      this.lengths.every((size: number, index: number) => size === other.lengths[index]);
  }

  dependsOnData(): boolean {
    return this.hasChoices || this.lengths.length > 0;
  }

  input(id: string, scope: string): A2uiInstance | undefined {
    return this.inputs.get(scope.length + ':' + scope + id);
  }

  hasButton(id: string, scope: string): boolean {
    return this.buttons.has(scope.length + ':' + scope + id);
  }

  static resolve(value: Object | undefined, data: Record<string, Object>, scope: string): Object | undefined {
    const path = A2uiBinding.path(value);
    if (path === undefined) { return value; }
    return JsonPointer.get(data, A2uiV09.pointer(path, scope));
  }

  private visit(surface: A2uiSurface, id: string, scope: string, path: string[], result: A2uiInstance[]): void {
    if (!A2uiRenderGuard.canEnter(id, path)) { throw new Error('Invalid component path'); }
    const node = surface.components.get(id);
    if (!node) { return; }
    const extra = node.table ? node.table.length * node.table[0].length : (node.options?.length ?? 0);
    this.count += 1 + extra;
    if (this.count > A2uiGraphLimits.MAX_RENDER_NODES) { throw new Error('Too many rendered components'); }
    if (node.type === 'choicePicker') {
      this.hasChoices = true;
      const value = A2uiLayout.resolve(node.props.get('value'), surface.data, scope);
      if (value !== undefined && !A2uiChoices.valid(value)) { throw new Error('Invalid selection'); }
    }
    if (scope) {
      // 相对路径在嵌套模板展开之后才有完整的长度与深度。
      for (const key of node.props.keys()) {
        const binding = A2uiBinding.path(node.props.get(key));
        if (binding !== undefined) { A2uiV09.pointer(binding, scope); }
      }
      for (const option of node.options ?? []) {
        const binding = A2uiBinding.path(option.label);
        if (binding !== undefined) { A2uiV09.pointer(binding, scope); }
      }
      if (node.context) {
        for (const key of Object.keys(node.context)) {
          const binding = A2uiBinding.path(node.context[key]);
          if (binding !== undefined) { A2uiV09.pointer(binding, scope); }
        }
      }
    }
    const children: A2uiInstance[] = [];
    const next = path.concat(id);
    if (node.templatePath !== undefined) {
      if (node.children.length !== 1) { throw new Error('Expected one template component'); }
      const base = A2uiV09.pointer(node.templatePath, scope);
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
    const instance: A2uiInstance = { node, scope, children };
    if (['choicePicker', 'tabs', 'input', 'slider', 'checkbox'].includes(node.type)) {
      this.inputs.set(scope.length + ':' + scope + id, instance);
    }
    if (node.type === 'button') { this.buttons.add(scope.length + ':' + scope + id); }
    result.push(instance);
  }
}
