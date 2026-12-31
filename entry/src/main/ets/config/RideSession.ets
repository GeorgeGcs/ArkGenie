import {
  A2uiAction, A2uiActionType, A2uiClientMessage, A2uiOp, A2uiRendererController
} from '@arkgenie/genui';
import { RIDE_ID, ridePlan, RidePlan, RideOptions } from './RidePlan';

export type RideSubmit = (message: A2uiClientMessage) => Promise<void>;

function localConfirmation(_message: A2uiClientMessage): Promise<void> {
  return new Promise<void>((resolve) => { setTimeout(resolve, 550); });
}

function planPatch(plan: RidePlan, canConfirm: boolean): Record<string, Object> {
  const patch: Record<string, Object> = {};
  patch['plan'] = plan;
  patch['canConfirm'] = canConfirm;
  return patch;
}

/** The demo computes travel times locally. Older replies and cancelled
 * confirmations must never write to a regenerated message. */
export class RideSession {
  readonly options: RideOptions;
  private request: number = 0;
  private active: boolean = true;
  private confirm: RideSubmit;

  constructor(confirm: RideSubmit = localConfirmation, options: RideOptions = new RideOptions()) {
    this.options = options;
    this.confirm = confirm;
  }

  close(): void {
    this.request++;
    this.active = false;
  }

  async handle(action: A2uiAction, controller: A2uiRendererController): Promise<void> {
    if (!this.active || action.surfaceId !== RIDE_ID) { return; }
    const data = controller.surface(RIDE_ID)?.data;
    if (!data || typeof data['speed'] !== 'number' || typeof data['rest'] !== 'boolean') { return; }
    const speed = data['speed'] as number;
    const rest = data['rest'] as boolean;
    const plan = ridePlan(speed, rest);
    if (action.type === A2uiActionType.CHANGE && ['speed', 'rest'].includes(action.componentId)) {
      if (speed === this.options.speed && rest === this.options.rest) { return; }
      this.options.speed = speed;
      this.options.rest = rest;
      this.options.accepted = false;
      const ticket = ++this.request;
      const previous = data['plan'] as RidePlan;
      if (previous.ridingMinutes === plan.ridingMinutes && previous.restMinutes === plan.restMinutes &&
        data['canConfirm'] === true) { return; }
      // Coalesce a fast drag. Updating the graph tab never resets the plan.
      controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: RIDE_ID, path: '/canConfirm', value: false });
      await new Promise<void>((resolve) => { setTimeout(resolve, 80); });
      if (!this.active || ticket !== this.request) { return; }
      controller.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: RIDE_ID, data: planPatch(plan, true) });
      return;
    }
    if (action.type !== A2uiActionType.PRESS || action.componentId !== 'accept_btn' ||
      action.name !== 'select_plan' || !controller.modalContent(RIDE_ID) || data['canConfirm'] !== true) { return; }
    const ticket = this.request;
    controller.setActionGuard(() => this.active && ticket === this.request);
    const result = await controller.submit(action, async (message: A2uiClientMessage): Promise<Record<string, Object>> => {
      const fields = message.action.context;
      if (Object.keys(fields).length !== 3 || fields['speed'] !== speed ||
        fields['rest'] !== rest || fields['eta'] !== plan.eta) { throw new Error('行程已变化'); }
      await this.confirm(message);
      plan.status = '已选用这份计划';
      return planPatch(plan, false);
    });
    if (result === 'applied' && this.active && ticket === this.request) { this.options.accepted = true; }
  }
}
