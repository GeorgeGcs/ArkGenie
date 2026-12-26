/** 按固定间隔输出本地文本，不发起网络请求。 */

import { ChatRequest, ChatTask, ChatTransport, StreamCallbacks } from './ChatTransport';

const DEMO_REPLY: string =
  '你好，我是 **ArkGenie** 演示助手。这条回复来自本地 `MockTransport`，' +
  '用于在没有 API Key 的情况下体验流式对话。\n\n' +
  '当前消息支持：\n\n' +
  '- 逐词流式渲染\n' +
  '- 发送 / 停止切换\n' +
  '- 失败重试与重新生成\n\n' +
  '接入真实大模型时，只需把 transport 换成 `OpenAiCompatibleProvider`，' +
  '指向任意 OpenAI 兼容服务（DeepSeek、Qwen、智谱等）即可。';

class MockChatTask implements ChatTask {
  private cancelAction: () => void;

  constructor(cancelAction: () => void) {
    this.cancelAction = cancelAction;
  }

  cancel(): void {
    this.cancelAction();
  }
}

export class MockTransport implements ChatTransport {
  private intervalMs: number;

  private reply?: (request: ChatRequest) => string;

  constructor(intervalMs: number = 60, reply?: (request: ChatRequest) => string) {
    this.reply = reply;
    this.intervalMs = intervalMs;
  }

  send(request: ChatRequest, callbacks: StreamCallbacks): ChatTask {
    // 自定义回复可能是一长行协议数据，按 Unicode 码点分片。
    const tokens = this.reply ? (this.reply(request).match(/[\s\S]{1,32}/gu) ?? []) : DEMO_REPLY.split(/(\s+)/);
    let index = 0;
    let fullText = '';
    let cancelled = false;

    const timer = setInterval(() => {
      if (cancelled) {
        clearInterval(timer);
        return;
      }
      if (index >= tokens.length) {
        clearInterval(timer);
        callbacks.onComplete(fullText);
        return;
      }
      const delta = tokens[index];
      index++;
      fullText += delta;
      callbacks.onChunk(delta);
    }, this.intervalMs);

    const task: ChatTask = new MockChatTask((): void => {
        cancelled = true;
        clearInterval(timer);
      });
    return task;
  }
}
