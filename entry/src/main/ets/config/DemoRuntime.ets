import { common } from '@kit.AbilityKit';
import { A2uiClient } from '@arkgenie/genui';
import { ChatController, PreferencesSessionStore, SessionManager } from '@arkgenie/core';
import { DemoConfig } from './DemoConfig';
import { createDemoCatalog } from '../pages/DemoCatalog';

/** 示例的宿主集成点；页面只负责展示，存储由 Ability 生命周期管理。 */
export class DemoRuntime {
  private static store: PreferencesSessionStore | null = null;
  private static controller: ChatController | null = null;
  private static initialization: Promise<void> | null = null;

  static async initialize(context: common.Context): Promise<void> {
    if (DemoRuntime.initialization === null) {
      DemoRuntime.initialization = DemoRuntime.open(context);
    }
    await DemoRuntime.initialization;
  }

  static getController(): ChatController {
    if (DemoRuntime.controller === null) {
      throw new Error('DemoRuntime must be initialized before loading the page');
    }
    return DemoRuntime.controller;
  }

  static showExamples(): void {
    const controller = DemoRuntime.getController();
    if (controller.messages.length === 0) { return; }
    const empty = controller.sessionManager.sessions.find(item => item.messages.length === 0);
    if (empty) {
      controller.switchSession(empty.id);
    } else {
      controller.newSession();
    }
  }

  static async flush(): Promise<void> {
    if (DemoRuntime.initialization !== null) {
      await DemoRuntime.initialization;
    }
    if (DemoRuntime.controller !== null) {
      DemoRuntime.controller.stop();
      DemoRuntime.controller.sessionManager.persistCurrent();
    }
    if (DemoRuntime.store !== null) {
      await DemoRuntime.store.flush();
    }
  }

  private static async open(context: common.Context): Promise<void> {
    let sessions: SessionManager;
    try {
      DemoRuntime.store = await PreferencesSessionStore.open(context, {
        name: 'arkgenie_demo_sessions',
        onError: (error) => {
          console.error(`ArkGenie storage ${error.operation}: ${error.message}`);
        }
      });
      sessions = new SessionManager(DemoRuntime.store);
    } catch (e) {
      // 初始化失败时保留原文件，仅让本次示例以临时内存会话运行。
      DemoRuntime.store = null;
      sessions = new SessionManager();
      console.error('ArkGenie Preferences unavailable; this run uses an in-memory session.');
    }
    DemoRuntime.controller = new ChatController(DemoConfig.createTransport(context),
      A2uiClient.instruction(['packing.check', 'train.pick', 'route.plan', 'hike.signup',
        'register', 'grid_button_clicked'], createDemoCatalog()) +
        '\n示例事件及对应 surfaceId：packing.check 用 packing，train.pick 用 train，route.plan 用 route，' +
        'hike.signup 用 signup，register 用 advanced-form，grid_button_clicked 用 native-grid。' +
        '放映设置按钮 id 为 apply，context 只传 vol 和 bright。报名按钮 id 为 submit，context 需要 name、slot（morning 或 afternoon）、agreed。', sessions);
    DemoRuntime.showExamples();
  }
}
