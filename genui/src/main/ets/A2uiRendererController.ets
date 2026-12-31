import {
  A2uiAction, A2uiActionType, A2uiMessage, A2uiSurface, A2uiSurfaceStore,
  A2uiComponentContext, ComponentCatalog, A2uiParser, A2uiOp
} from './model/A2uiMessage';
import { A2uiClient, A2uiClientMessage, A2uiModelMessage } from './A2uiClient';
import { A2uiBinding } from './model/JsonPointer';
import { A2uiLayout, A2uiInstance } from './model/A2uiLayout';
import { A2uiDateTime } from './model/A2uiDateTime';
import { A2uiIndex, A2uiLiteral } from './model/A2uiProfile';
import { A2uiTextFormat } from './model/A2uiTextFormat';
import { A2uiDataModel } from './model/A2uiDataModel';
import { A2uiChoices, A2uiOption } from './model/A2uiChoices';

export enum A2uiSubmitStatus {
  APPLIED = 'applied',
  BUSY = 'busy',
  FAILED = 'failed',
  STALE = 'stale'
}

interface Submission {
  componentId: string;
  scope: string;
  pending: boolean;
  error: string;
}

interface PressSource {
  id: string;
  scope: string;
  componentId: string;
  name: string;
}

@ObservedV2
export class A2uiRendererController {
  @Trace version: number = 0;
  @Trace private interactionRevision: number = 0;
  readonly catalog: ComponentCatalog;
  private store: A2uiSurfaceStore;
  private modals: Map<string, A2uiInstance> = new Map();
  private submissions: Map<string, Submission> = new Map();
  private sources: Map<string, PressSource> = new Map();
  private dispatched: WeakMap<A2uiAction, PressSource> = new WeakMap();
  // A later component patch can hide a password field while its value remains in the model.
  private protectedPaths: WeakMap<A2uiSurface, Set<string>> = new WeakMap();
  private modelPolicy: (surfaceId: string) => boolean = () => false;
  private eventPolicy: ((action: A2uiAction) => boolean) | undefined = undefined;
  private streamReady: () => boolean;
  private isCurrent: () => boolean = () => true;
  private actionListener: (action: A2uiAction) => void = () => {};

  constructor(catalog: ComponentCatalog = new ComponentCatalog(), streamReady: () => boolean = () => true) {
    this.streamReady = streamReady;
    this.catalog = catalog;
    this.store = new A2uiSurfaceStore(catalog);
  }

  /** Sending the data model is a separate opt-in from handling a button. */
  setModelPolicy(policy: (surfaceId: string) => boolean): void {
    this.modelPolicy = policy;
    this.version++;
  }

  setEventPolicy(policy: (action: A2uiAction) => boolean): void { this.eventPolicy = policy; }

  canSync(surfaceId: string): boolean {
    const surface = this.store.get(surfaceId);
    if (!surface?.sendDataModel || this.pending(surfaceId) || this.protectedPaths.has(surface)) { return false; }
    for (const node of surface.components.values()) {
      if (node.props.get('obscured') === true) { return false; }
    }
    try { return this.modelPolicy(surfaceId) === true; } catch (_) { return false; }
  }

  modelMessage(): A2uiModelMessage | undefined {
    const surfaces: Record<string, Object> = {};
    for (const surface of this.store.all()) {
      if (!surface.sendDataModel) { continue; }
      if (!this.canSync(surface.id)) { return undefined; }
      surfaces[surface.id] = A2uiDataModel.object(surface.data);
    }
    if (!Object.keys(surfaces).length) { return undefined; }
    A2uiDataModel.validate(surfaces);
    return { version: this.catalog.profile.version, surfaces };
  }

  pending(surfaceId: string): boolean {
    const version = this.version;
    if (!this.streamReady()) { return true; }
    const surface = this.store.get(surfaceId);
    if (!surface?.version) { return false; }
    return !surface.rootIds.length || surface.layout?.pending === true;
  }

  setActionListener(listener: (action: A2uiAction) => void): void {
    this.actionListener = listener;
  }

  /** Captured at submission time. ChatView binds the current message and session here. */
  setActionGuard(isCurrent: () => boolean): void {
    this.isCurrent = isCurrent;
  }

  apply(message: A2uiMessage): string[] {
    return this.update(message, '');
  }

  private update(message: A2uiMessage, editingScope: string): string[] {
    const id = message.surfaceId;
    const modal = this.modals.get(id);
    const trigger = modal?.children[0];
    const content = modal?.children[1];
    const result = this.store.apply(message, editingScope);
    if (result.valid && !result.unchanged) {
      if (modal && ((!this.catalog.profile.strict && message.op !== A2uiOp.UPDATE_DATA) ||
        this.surface(id)?.layout?.modal(modal.node.id, modal.scope) !== modal ||
        modal.children[0] !== trigger || modal.children[1] !== content)) {
        this.modals.delete(id);
        this.interactionRevision++;
      }
      this.cancelSubmit(id);
      this.version++;
    }
    return result.errors;
  }

  applyJson(json: string): string[] {
    try {
      const messages = A2uiParser.parse(json, this.catalog);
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

  componentContext(surfaceId: string, item: A2uiInstance): A2uiComponentContext {
    const props: Record<string, Object> = {};
    for (const key of this.catalog.allowedProps(item.node.type)) {
      const value = this.resolve(surfaceId, item.node.id, key, item.scope);
      if (typeof value === 'string' || typeof value === 'boolean' || typeof value === 'number') {
        props[key] = value;
      }
    }
    return { surfaceId, componentId: item.node.id, scope: item.scope, props };
  }

  // AGenUI ModalComponent (Apache-2.0): child zero opens the dialog, child one stays off the page.
  openModal(surfaceId: string, id: string, scope: string = ''): boolean {
    const modal = this.surface(surfaceId)?.layout?.modal(id, scope);
    if (!modal || this.pending(surfaceId) || modal.children.length !== 2 ||
      this.modals.has(surfaceId) || this.isSubmitting(surfaceId)) {
      return false;
    }
    const trigger = modal.children[0];
    if (trigger.node.type === 'button' && !this.canPress(surfaceId, trigger.node.id, scope)) { return false; }
    this.cancelSubmit(surfaceId);
    this.modals.set(surfaceId, modal);
    this.interactionRevision++;
    return true;
  }

  modalContent(surfaceId: string): A2uiInstance | undefined {
    const revision = this.interactionRevision;
    return this.modals.get(surfaceId)?.children[1];
  }

  dismissModal(surfaceId: string): void {
    if (this.modals.delete(surfaceId)) {
      this.cancelSubmit(surfaceId);
      this.interactionRevision++;
    }
  }

  cancelSubmit(surfaceId: string): void {
    this.sources.delete(surfaceId);
    if (this.submissions.delete(surfaceId)) { this.interactionRevision++; }
  }

  isSubmitting(surfaceId: string, componentId?: string, scope: string = ''): boolean {
    const revision = this.interactionRevision;
    const state = this.submissions.get(surfaceId);
    return state?.pending === true && (componentId === undefined ||
      (state.componentId === componentId && state.scope === scope));
  }

  submitError(surfaceId: string, componentId: string, scope: string = ''): string {
    const revision = this.interactionRevision;
    const state = this.submissions.get(surfaceId);
    return state?.componentId === componentId && state.scope === scope ? state.error : '';
  }

  /** The host chooses which events to submit. Only a current result may update this surface. */
  async submit(event: A2uiAction, send: (message: A2uiClientMessage) => Promise<Record<string, Object>>,
    failureText: string = '提交失败，请重试'): Promise<A2uiSubmitStatus> {
    const id = event.surfaceId;
    if (this.isSubmitting(id)) { return A2uiSubmitStatus.BUSY; }
    const current = this.isCurrent;
    const scope = event.scope ?? '';
    const source = this.dispatched.get(event);
    if (!source || source !== this.sources.get(id) || source.id !== id || source.componentId !== event.componentId ||
      source.name !== event.name || source.scope !== scope || event.type !== A2uiActionType.PRESS ||
      !current() || !this.canPress(id, event.componentId, scope)) {
      return A2uiSubmitStatus.STALE;
    }
    const state: Submission = { componentId: event.componentId, scope, pending: true, error: '' };
    this.submissions.set(id, state);
    this.interactionRevision++;
    let patch: Record<string, Object> | undefined;
    try { patch = await send(A2uiClient.actionMessage(event)); }
    catch (e) { patch = undefined; }
    // A cancelled promise can finish after a retry has already started.
    if (this.submissions.get(id) !== state) { return A2uiSubmitStatus.STALE; }
    if (!current()) {
      this.dismissModal(id);
      this.cancelSubmit(id);
      return A2uiSubmitStatus.STALE;
    }
    if (patch !== undefined && this.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: id, data: patch }).length === 0) {
      this.dismissModal(id);
      this.cancelSubmit(id);
      return A2uiSubmitStatus.APPLIED;
    }
    state.pending = false;
    state.error = failureText;
    this.interactionRevision++;
    return A2uiSubmitStatus.FAILED;
  }

  emitAction(action: A2uiAction): void {
    if (!this.pending(action.surfaceId)) { this.actionListener(action); }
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

  buttonEnabled(surfaceId: string, componentId: string, scope: string = ''): boolean {
    const revision = this.version;
    const node = this.store.get(surfaceId)?.components.get(componentId);
    if (!node || node.type !== 'button' || this.pending(surfaceId) || this.isSubmitting(surfaceId)) { return false; }
    if (node.props.get('enabled') !== undefined && this.resolve(surfaceId, componentId, 'enabled', scope) !== true) {
      return false;
    }
    return !this.catalog.profile.modern || this.validationError(surfaceId, componentId, scope) === '';
  }

  private canPress(surfaceId: string, componentId: string, scope: string): boolean {
    const surface = this.store.get(surfaceId);
    const node = surface?.components.get(componentId);
    if (!surface || !node || node.type !== 'button' || this.pending(surfaceId) || this.isSubmitting(surfaceId)) { return false; }
    const button = surface.layout?.button(componentId, scope);
    if (surface.layout && !button) { return false; }
    const enabled = node.props.get('enabled');
    if (enabled !== undefined && A2uiLayout.resolve(enabled, surface.data, scope) !== true) { return false; }
    if (button && this.validationError(surfaceId, componentId, scope)) {
      button.touched = true;
      this.version++;
      return false;
    }
    return true;
  }

  press(surfaceId: string, componentId: string, scope: string = ''): void {
    const surface = this.store.get(surfaceId);
    const node = surface?.components.get(componentId);
    if (!surface || !node || !this.canPress(surfaceId, componentId, scope)) { return; }
    const shared = surface.layout?.button(componentId, scope)?.opensModal;
    if (shared) {
      this.openModal(surfaceId, shared, scope);
      return;
    }
    const name = this.resolve(surfaceId, componentId, 'action', scope) ?? componentId;
    if (typeof name !== 'string' || name.trim() === '') { return; }
    const action: A2uiAction = { type: node.props.get('request') === true ?
      A2uiActionType.FUNCTION_REQUEST : A2uiActionType.PRESS, name, surfaceId, componentId };
    if (scope) { action.scope = scope; }
    if (surface.version) { action.version = surface.version; }
    const description = this.resolve(surfaceId, componentId, 'userMessage', scope);
    if (typeof description === 'string') { action.userMessage = description; }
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
    if (surface.version && !this.allowEvent(surface, node.id, action, scope)) { return; }
    if (action.type === A2uiActionType.PRESS) {
      const source: PressSource = { id: surfaceId, scope, componentId, name };
      this.sources.set(surfaceId, source);
      this.dispatched.set(action, source);
    }
    this.emitAction(action);
  }

  private allowEvent(surface: A2uiSurface, componentId: string, action: A2uiAction, scope: string): boolean {
    const source = surface.components.get(componentId);
    const targets = new Set<string>();
    this.protectedPaths.get(surface)?.forEach((path: string) => { targets.add(path); });
    // The button and the password need not belong to the same template row.
    for (const field of surface.layout?.obscuredInputs() ?? []) {
      const path = A2uiBinding.path(field.node.props.get('value'));
      if (path !== undefined) { targets.add(A2uiBinding.pointer(path, field.scope)); }
      const secret = this.resolve(surface.id, field.node.id, 'value', field.scope);
      if (typeof secret === 'string' && secret.length && (action.userMessage?.includes(secret) ||
        this.includesText(action.context, secret))) { return false; }
    }
    for (const target of targets) {
      if (source?.context && Object.keys(source.context).some((key: string) =>
        this.referencesPassword(source.context?.[key], target, scope))) { return false; }
      if (this.referencesPassword(source?.props.get('userMessage'), target, scope)) { return false; }
    }
    if (!this.eventPolicy) { return true; }
    try { return this.eventPolicy(action) === true; } catch (_) { return false; }
  }

  private includesText(value: Object | undefined, text: string): boolean {
    if (typeof value === 'string') { return value.includes(text); }
    if (!value || typeof value !== 'object') { return false; }
    const record = value as Record<string, Object>;
    return Object.keys(record).some((key: string) => this.includesText(record[key], text));
  }

  private referencesPassword(value: Object | undefined, target: string, scope: string): boolean {
    if (value instanceof A2uiLiteral) {
      return Object.keys(value.entries).some((key: string) => this.referencesPassword(value.entries[key], target, scope));
    }
    if (Array.isArray(value)) {
      return (value as Object[]).some((item: Object) => this.referencesPassword(item, target, scope));
    }
    if (value instanceof A2uiIndex) { return this.referencesPassword(value.offset, target, scope); }
    const path = A2uiBinding.path(value);
    const paths = value instanceof A2uiTextFormat ? value.paths : (path === undefined ? [] : [path]);
    return paths.some((source: string) => {
      const pointer = A2uiBinding.pointer(source, scope);
      return target === pointer || target.startsWith(pointer + '/');
    });
  }

  picker(surfaceId: string, componentId: string, scope: string = ''): A2uiDateTime | undefined {
    const surface = this.surface(surfaceId);
    const item = surface?.layout?.input(componentId, scope);
    if (!surface || item?.node.type !== 'dateTime') { return undefined; }
    return A2uiLayout.picker(item.node, surface.data, scope, item.input);
  }

  changeValue(surfaceId: string, componentId: string, value: Object, scope: string = ''): string[] {
    if (this.pending(surfaceId)) { return ['Card is still loading']; }
    const surface = this.store.get(surfaceId);
    const node = surface?.components.get(componentId);
    const item = surface?.layout?.input(componentId, scope);
    if (!node || !['input', 'dateTime', 'checkbox', 'slider', 'choicePicker', 'tabs'].includes(node.type) ||
      (surface?.layout && !item)) { return ['Input component does not exist']; }
    if ((node.type === 'checkbox' && typeof value !== 'boolean') ||
      (node.type === 'slider' && (!surface || typeof value !== 'number' ||
        !A2uiLayout.sliderAccepts(node, surface.data, scope, value))) ||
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
        if (surface?.version && node.props.get('obscured') === true) {
          const paths = this.protectedPaths.get(surface) ?? new Set<string>();
          paths.add(path);
          this.protectedPaths.set(surface, paths);
        }
      } catch (e) { return [(e as Error).message]; }
    } else if (item) {
      this.cancelSubmit(surfaceId);
      item.input = Array.isArray(value) ? (value as string[]).slice() : value;
      this.version++;
    }
    if (item) { item.touched = true; }
    const action: A2uiAction = { type: A2uiActionType.CHANGE, surfaceId, componentId, value };
    if (scope) { action.scope = scope; }
    if (surface?.version && (node.props.get('obscured') === true ||
      (binding !== undefined && this.protectedPaths.get(surface)?.has(A2uiBinding.pointer(binding, scope))))) {
      action.value = undefined;
    }
    this.emitAction(action);
    return [];
  }
}
