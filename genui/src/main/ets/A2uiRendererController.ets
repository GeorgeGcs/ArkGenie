import {
  A2uiAction, A2uiActionType, A2uiMessage, A2uiSurface, A2uiSurfaceStore,
  ComponentCatalog, A2uiParser, A2uiOp
} from './model/A2uiMessage';
import { A2uiBinding } from './model/JsonPointer';
import { A2uiLayout, A2uiInstance } from './model/A2uiLayout';
import { A2uiDateTime } from './model/A2uiDateTime';
import { A2uiDataModel } from './model/A2uiDataModel';
import { A2uiChoices, A2uiOption } from './model/A2uiChoices';

@ObservedV2
export class A2uiRendererController {
  @Trace version: number = 0;
  readonly catalog: ComponentCatalog;
  private store: A2uiSurfaceStore;
  private actionListener: (action: A2uiAction) => void = () => {};

  constructor(catalog: ComponentCatalog = new ComponentCatalog()) {
    this.catalog = catalog;
    this.store = new A2uiSurfaceStore(catalog);
  }

  setActionListener(listener: (action: A2uiAction) => void): void {
    this.actionListener = listener;
  }

  apply(message: A2uiMessage): string[] {
    return this.update(message, '');
  }

  private update(message: A2uiMessage, editingScope: string): string[] {
    const result = this.store.apply(message, editingScope);
    if (result.valid) { this.version++; }
    return result.errors;
  }

  applyJson(json: string): string[] {
    try {
      const messages = A2uiParser.parse(json);
      const errors: string[] = [];
      for (const message of messages) { errors.push(...this.apply(message)); }
      return errors;
    } catch (e) {
      return ['A2UI parse error: ' + (e as Error).message];
    }
  }

  surface(surfaceId: string): A2uiSurface | undefined {
    return this.store.get(surfaceId);
  }

  roots(surfaceId: string): A2uiInstance[] {
    const surface = this.surface(surfaceId);
    if (!surface) { return []; }
    if (surface.layout) { return surface.layout.roots; }
    try { return new A2uiLayout(surface).roots; }
    catch (e) { return []; }
  }

  resolve(surfaceId: string, componentId: string, property: string, scope: string = ''): Object | undefined {
    return this.store.resolve(surfaceId, componentId, property, scope);
  }

  emitAction(action: A2uiAction): void {
    this.actionListener(action);
  }

  optionLabel(surfaceId: string, option: A2uiOption, scope: string): string {
    const surface = this.surface(surfaceId);
    if (!surface) { return ''; }
    const label = A2uiLayout.resolve(option.label, surface.data, scope);
    return typeof label === 'string' ? label : '';
  }

  selectOption(surfaceId: string, componentId: string, index: number, scope: string = ''): string[] {
    const node = this.surface(surfaceId)?.components.get(componentId);
    const option = node?.options?.[index];
    if (!node || !option) { return ['Unknown option']; }
    if (node.type === 'tabs') { return this.changeValue(surfaceId, componentId, index, scope); }
    const current = this.resolve(surfaceId, componentId, 'value', scope);
    const value = A2uiChoices.toggle(current, option.value, node.props.get('multiple') === true);
    return this.changeValue(surfaceId, componentId, value, scope);
  }

  validationError(surfaceId: string, componentId: string, scope: string = '', touchedOnly: boolean = false): string {
    const surface = this.store.get(surfaceId);
    const layout = surface?.layout;
    const item = layout?.input(componentId, scope) ?? layout?.button(componentId, scope);
    if (!surface || !item?.node.checks || (touchedOnly && !item.touched)) { return ''; }
    return item.node.checks.firstError((value: Object): Object | undefined =>
      A2uiLayout.resolve(value, surface.data, scope), this.resolve(surfaceId, componentId, 'value', scope));
  }

  press(surfaceId: string, componentId: string, scope: string = ''): void {
    const surface = this.store.get(surfaceId);
    const node = surface?.components.get(componentId);
    if (!surface || !node || node.type !== 'button') { return; }
    const button = surface.layout?.button(componentId, scope);
    if (surface.layout && !button) { return; }
    const enabled = node.props.get('enabled');
    if (enabled !== undefined && A2uiLayout.resolve(enabled, surface.data, scope) !== true) { return; }
    if (button && this.validationError(surfaceId, componentId, scope)) {
      button.touched = true;
      this.version++;
      return;
    }
    const name = this.resolve(surfaceId, componentId, 'action', scope) ?? componentId;
    if (typeof name !== 'string' || name.trim() === '') { return; }
    const action: A2uiAction = { type: node.props.get('request') === true ?
      A2uiActionType.FUNCTION_REQUEST : A2uiActionType.PRESS, name, surfaceId, componentId };
    if (scope) { action.scope = scope; }
    if (node.context) {
      const context: Record<string, Object> = {};
      for (const key of Object.keys(node.context)) {
        const value = A2uiLayout.resolve(node.context[key], surface.data, scope);
        if (value !== undefined) { context[key] = value; }
      }
      // 多个参数可指向同一份数据，按展开后的总大小检查，再交给宿主。
      try { action.context = A2uiDataModel.object(context, true); }
      catch (e) { return; }
    }
    this.emitAction(action);
  }

  picker(surfaceId: string, componentId: string, scope: string = ''): A2uiDateTime | undefined {
    const surface = this.surface(surfaceId);
    const item = surface?.layout?.input(componentId, scope);
    if (!surface || item?.node.type !== 'dateTime') { return undefined; }
    return A2uiLayout.picker(item.node, surface.data, scope, item.input);
  }

  changeValue(surfaceId: string, componentId: string, value: Object, scope: string = ''): string[] {
    const surface = this.store.get(surfaceId);
    const node = surface?.components.get(componentId);
    const item = surface?.layout?.input(componentId, scope);
    if (!node || !['input', 'dateTime', 'checkbox', 'slider', 'choicePicker', 'tabs'].includes(node.type) ||
      (surface?.layout && !item)) { return ['Input component does not exist']; }
    if ((node.type === 'checkbox' && typeof value !== 'boolean') ||
      (node.type === 'slider' && (typeof value !== 'number' || !Number.isFinite(value))) ||
      (node.type === 'input' && (typeof value !== 'string' || value.length > 1048576)) ||
      (node.type === 'dateTime' && !this.picker(surfaceId, componentId, scope)?.accepts(value)) ||
      (node.type === 'choicePicker' && !A2uiChoices.valid(value, node.options ?? [], node.props.get('multiple') === true)) ||
      (node.type === 'tabs' && (typeof value !== 'number' || !Number.isInteger(value) ||
        value < 0 || value >= (node.options?.length ?? 0)))) { return ['Invalid input value']; }
    const binding = A2uiBinding.path(node.props.get('value'));
    if (binding !== undefined) {
      try {
        const path = A2uiBinding.pointer(binding, scope);
        const errors = this.update({ op: A2uiOp.UPDATE_DATA, surfaceId, path, value }, scope);
        if (errors.length > 0) { return errors; }
      } catch (e) { return [(e as Error).message]; }
    } else if (item) {
      item.input = Array.isArray(value) ? (value as string[]).slice() : value;
      this.version++;
    }
    if (item) { item.touched = true; }
    const action: A2uiAction = { type: A2uiActionType.CHANGE, surfaceId, componentId, value };
    if (scope) { action.scope = scope; }
    this.emitAction(action);
    return [];
  }
}
