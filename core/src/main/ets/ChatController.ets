/** 管理请求状态、消息缓冲和会话同步。 */

import { Attachment, ChatMessage, MessageRole, MessageStatus, WireMessage } from './model/ChatMessage';
import { ChatEventBus, ChatEventType } from './event/ChatEventBus';
import { SessionManager } from './session/SessionManager';
import { ChatTask, ChatRequest, ChatTransport, StreamCallbacks, ToolCall } from './transport/ChatTransport';
import { genId } from './utils/Id';

interface MessageSentPayload {
  content: string;
  attachments: Attachment[];
}

interface RegeneratePayload {
  regenerate: boolean;
}

interface MessageChunkPayload {
  delta: string;
}

interface MessageReceivedPayload {
  content: string;
}

interface ErrorPayload {
  message: string;
}

interface ToolCallEventPayload {
  name: string;
  callId?: string;
  arguments?: Object;
  status?: string;
  result?: Object;
}

export interface ChatContextPolicy {
  /** 保留最近完整轮次，默认 20。 */
  maxRounds?: number;
  /** 历史正文字符预算（非 token）；最新一轮和 system prompt 始终保留。默认 32000。 */
  maxCharacters?: number;
}

@ObservedV2
export class ChatController {
  @Trace messages: ChatMessage[] = [];
  @Trace isGenerating: boolean = false;
  @Trace inputEnabled: boolean = true;
  @Trace contentRevision: number = 0;
  // Distinguish leaving and reopening the same session while a card request is pending.
  @Trace sessionRevision: number = 0;

  private transport: ChatTransport;
  private currentTask: ChatTask | null = null;
  private pendingDelta: string = '';
  private pendingTargetId: string = '';
  private flushTimer: number | null = null;
  private systemPrompt: string = '';
  private requestSequence: number = 0;
  private activeRequestId: number = 0;
  private activeTargetId: string = '';
  private changingSession: boolean = false;
  @Trace private sessionId: string = '';
  private sessions: SessionManager;
  private events: ChatEventBus;
  private contextPolicy: ChatContextPolicy = { maxRounds: 20, maxCharacters: 32000 };
  private persistTimer: number | null = null;

  constructor(transport: ChatTransport, systemPrompt: string = '', sessionManager?: SessionManager,
    eventBus?: ChatEventBus) {
    this.transport = transport;
    this.systemPrompt = systemPrompt;
    this.sessions = sessionManager ?? new SessionManager();
    this.events = eventBus ?? new ChatEventBus();

    let current = this.sessions.current;
    if (!current) {
      current = this.sessions.create();
    }
    this.sessionId = current.id;
    this.messages = current.messages;
  }

  get eventBus(): ChatEventBus {
    return this.events;
  }

  get sessionManager(): SessionManager {
    return this.sessions;
  }

  @Computed
  get currentSessionId(): string {
    return this.sessionId;
  }

  setContextPolicy(policy: ChatContextPolicy): void {
    const maxRounds = policy.maxRounds ?? 20;
    const maxCharacters = policy.maxCharacters ?? 32000;
    if (!Number.isInteger(maxRounds) || maxRounds < 1 ||
      !Number.isInteger(maxCharacters) || maxCharacters < 1) {
      throw new Error('Context limits must be positive integers');
    }
    this.contextPolicy = { maxRounds, maxCharacters };
  }

  /** 宿主后台保存前调用；先把 UI 缓冲同步到会话快照。 */
  persistCurrent(): void {
    const target = this.findById(this.activeTargetId);
    if (target) {
      this.flushFor(target, this.activeRequestId);
    }
    this.persistMessages();
  }

  /** 生成期间不能切换传输实例。 */
  setTransport(transport: ChatTransport): boolean {
    if (this.isGenerating) {
      return false;
    }
    this.transport = transport;
    return true;
  }

  /** 返回是否接收消息；传输失败由消息状态和事件报告。 */
  send(text: string): boolean {
    return this.sendWithAttachments(text, []);
  }

  /** 发送文本及附件元数据，不读取或上传附件内容。 */
  sendWithAttachments(text: string, attachments: Attachment[]): boolean {
    const trimmed = text.trim();
    if (trimmed.length === 0 || this.isGenerating || this.changingSession || !this.inputEnabled) {
      return false;
    }
    const userMsg = new ChatMessage(genId('u'), MessageRole.USER, trimmed);
    userMsg.status = MessageStatus.DONE;
    userMsg.attachments = attachments.slice();
    this.messages.push(userMsg);

    const assistantMsg = new ChatMessage(genId('a'), MessageRole.ASSISTANT, '');
    this.messages.push(assistantMsg);
    const sentPayload: MessageSentPayload = {
      content: trimmed,
      attachments: userMsg.attachments
    };
    this.requestStream(assistantMsg, ChatEventType.MESSAGE_SENT, userMsg.id, sentPayload);
    return true;
  }

  /** 停止当前生成。回调失效先于 cancel，避免同步/迟到回调改写状态。 */
  stop(): void {
    if (!this.isGenerating && this.currentTask === null) {
      return;
    }
    const requestId = this.activeRequestId;
    const sessionId = this.sessionId;
    const messages = this.messages;
    const target = this.findById(this.activeTargetId);
    if (target && requestId !== 0) {
      this.flushFor(target, requestId);
      target.status = MessageStatus.CANCELLED;
    }
    // 在调用外部 Transport、SessionStore 或事件监听器前完成状态终结。
    const task = this.currentTask;
    this.finishRequest(requestId);
    try {
      if (target && requestId !== 0) {
        this.persistMessages(sessionId, messages);
      }
    } finally {
      // 存储和监听器均不得阻止取消；cancel 同步切换会话也不会漏存旧消息。
      if (task) {
        try {
          task.cancel();
        } catch (e) {
          // 状态已取消，忽略传输层清理异常。
        }
      }
    }
    if (target && requestId !== 0) {
      this.events.emit(ChatEventType.MESSAGE_CANCELLED, sessionId, target.id);
    }
  }

  regenerate(): void {
    if (this.isGenerating || this.changingSession) {
      return;
    }
    const last = this.lastAssistant();
    if (!last) {
      return;
    }
    const regeneratePayload: RegeneratePayload = { regenerate: true };
    this.requestStream(last, ChatEventType.MESSAGE_RETRY, last.id, regeneratePayload);
  }

  /** 重试失败气泡或被取消的回复。 */
  retry(messageId: string): void {
    if (this.isGenerating || this.changingSession) {
      return;
    }
    const target = this.findById(messageId);
    if (!target || target.role !== MessageRole.ASSISTANT) {
      return;
    }
    this.requestStream(target, ChatEventType.MESSAGE_RETRY, target.id);
  }

  // 切换期间 cancel 和取消事件可能同步回调，不能在即将离开的会话启动新请求。
  private stopForSessionChange(): void {
    this.changingSession = true;
    try {
      this.stop();
    } finally {
      this.changingSession = false;
    }
  }

  clear(): void {
    if (this.changingSession) { return; }
    this.stopForSessionChange();
    this.sessionRevision++;
    this.messages = [];
    this.persistMessages();
  }

  newSession(title: string = '新会话'): string {
    if (this.changingSession) { return this.sessionId; }
    this.stopForSessionChange();
    const session = this.sessions.create(title);
    this.sessionRevision++;
    this.sessionId = session.id;
    this.messages = session.messages;
    return session.id;
  }

  /** 切换会话并返回是否成功。 */
  switchSession(sessionId: string): boolean {
    if (sessionId === this.sessionId) {
      return true;
    }
    if (this.changingSession) { return false; }
    this.stopForSessionChange();
    const session = this.sessions.select(sessionId);
    if (!session) {
      return false;
    }
    this.sessionRevision++;
    this.sessionId = session.id;
    this.messages = session.messages;
    return true;
  }

  deleteSession(sessionId: string): boolean {
    if (this.changingSession) { return false; }
    if (sessionId === this.sessionId) {
      this.stopForSessionChange();
    }
    const deleted = this.sessions.delete(sessionId);
    if (!deleted) {
      return false;
    }
    let current = this.sessions.current;
    if (!current) {
      current = this.sessions.create();
    }
    if (this.sessionId !== current.id) { this.sessionRevision++; }
    this.sessionId = current.id;
    this.messages = current.messages;
    return true;
  }

  private lastAssistant(): ChatMessage | null {
    for (let i = this.messages.length - 1; i >= 0; i--) {
      if (this.messages[i].role === MessageRole.ASSISTANT) {
        return this.messages[i];
      }
    }
    return null;
  }

  private findById(id: string): ChatMessage | null {
    if (id.length === 0) {
      return null;
    }
    for (const message of this.messages) {
      if (message.id === id) {
        return message;
      }
    }
    return null;
  }

  private buildWireMessages(excludeId: string): WireMessage[] {
    const wires: WireMessage[] = [];
    if (this.systemPrompt.length > 0) {
      wires.push({ role: MessageRole.SYSTEM.toString(), content: this.systemPrompt });
    }
    for (const message of this.messages) {
      // 重试历史回复只使用该回复之前的上下文；后续消息保留在本地。
      if (message.id === excludeId) {
        break;
      }
      if (message.role === MessageRole.SYSTEM) {
        continue;
      }
      if (message.status === MessageStatus.ERROR || message.status === MessageStatus.CANCELLED) {
        continue;
      }
      wires.push(message.toWire());
    }
    const start = this.systemPrompt.length > 0 ? 1 : 0;
    let rounds = 0;
    let characters = 0;
    let keepFrom = wires.length;
    for (let i = wires.length - 1; i >= start; i--) {
      characters += wires[i].content.length;
      if (wires[i].role === MessageRole.USER) {
        if (rounds > 0 && (rounds >= (this.contextPolicy.maxRounds ?? 20) ||
          characters > (this.contextPolicy.maxCharacters ?? 32000))) {
          break;
        }
        rounds += 1;
        keepFrom = i;
      }
    }
    return wires.slice(0, start).concat(wires.slice(keepFrom));
  }

  private requestStream(target: ChatMessage, event: ChatEventType, messageId: string, payload?: Object): void {
    const sessionId = this.sessionId;
    const messages = this.messages;
    this.cancelFlush();
    const requestId = ++this.requestSequence;
    this.activeRequestId = requestId;
    this.activeTargetId = target.id;
    this.pendingDelta = '';
    this.pendingTargetId = target.id;
    this.isGenerating = true;
    target.generation++;
    target.content = '';
    target.errorText = '';
    target.status = MessageStatus.SENDING;
    const request: ChatRequest = { messages: this.buildWireMessages(target.id) };

    // 先固定上下文。存储和事件回调都可能在 send 返回前停止请求或切换会话。
    if (event === ChatEventType.MESSAGE_SENT) {
      this.persistMessages(sessionId, messages);
      if (!this.isActive(requestId, target.id)) { return; }
    }
    this.events.emit(event, sessionId, messageId, payload);
    if (!this.isActive(requestId, target.id)) { return; }

    const callbacks: StreamCallbacks = {
      onChunk: (delta: string): void => {
        if (!this.isActive(requestId, target.id)) {
          return;
        }
        if (target.status === MessageStatus.SENDING) {
          target.status = MessageStatus.STREAMING;
        }
        this.pendingDelta += delta;
        const chunkPayload: MessageChunkPayload = { delta };
        this.scheduleFlush(target, requestId);
        this.events.emit(ChatEventType.MESSAGE_CHUNK, sessionId, target.id, chunkPayload);
      },
      onComplete: (fullText: string): void => {
        if (!this.isActive(requestId, target.id)) {
          return;
        }
        this.flushFor(target, requestId);
        target.content = fullText;
        this.contentRevision += 1;
        target.status = MessageStatus.DONE;
        target.errorText = '';
        this.finishRequest(requestId);
        this.persistMessages(sessionId, messages);
        const receivedPayload: MessageReceivedPayload = { content: fullText };
        this.events.emit(ChatEventType.MESSAGE_RECEIVED, sessionId, target.id, receivedPayload);
        this.events.emit(ChatEventType.MESSAGE_COMPLETED, sessionId, target.id);
      },
      onError: (err: Error): void => {
        if (!this.isActive(requestId, target.id)) {
          return;
        }
        this.flushFor(target, requestId);
        target.status = MessageStatus.ERROR;
        target.errorText = err.message;
        this.finishRequest(requestId);
        this.persistMessages(sessionId, messages);
        const errorPayload: ErrorPayload = { message: err.message };
        this.events.emit(ChatEventType.ERROR, sessionId, target.id, errorPayload);
      },
      onToolCall: (tool: ToolCall): void => {
        if (!this.isActive(requestId, target.id)) {
          return;
        }
        const toolPayload: ToolCallEventPayload = {
          name: tool.name,
          callId: tool.callId,
          arguments: tool.arguments,
          status: tool.status,
          result: tool.result
        };
        this.events.emit(ChatEventType.TOOL_CALL, sessionId, target.id, toolPayload);
      }
    };

    let task: ChatTask;
    try {
      task = this.transport.send(request, callbacks);
    } catch (e) {
      // 自定义 Transport 的同步异常也要走统一错误状态机。
      callbacks.onError(new Error('Transport send failed'));
      return;
    }
    if (this.isActive(requestId, target.id)) {
      this.currentTask = task;
    } else {
      // 处理同步完成的 Transport，避免把已完成任务错误地挂到当前状态。
      try {
        task.cancel();
      } catch (e) {
        // 忽略取消异常。
      }
    }
  }

  private scheduleFlush(target: ChatMessage, requestId: number): void {
    if (this.flushTimer !== null) {
      return;
    }
    this.flushTimer = setTimeout(() => {
      this.flushTimer = null;
      if (this.isActive(requestId, target.id)) {
        this.flushFor(target, requestId);
      }
    }, 50);
  }

  private flushFor(target: ChatMessage, requestId: number): void {
    if (this.pendingTargetId !== target.id || this.pendingDelta.length === 0) {
      return;
    }
    if (requestId !== this.activeRequestId && requestId !== 0) {
      return;
    }
    target.content += this.pendingDelta;
    this.pendingDelta = '';
    this.contentRevision += 1;
    // 归属保留到整个请求结束，后续 chunk 仍需写入同一条消息。
    this.schedulePersist();
  }

  private finishRequest(requestId: number): void {
    if (requestId !== this.activeRequestId) {
      return;
    }
    this.cancelFlush();
    this.activeRequestId = 0;
    this.activeTargetId = '';
    this.currentTask = null;
    this.pendingDelta = '';
    this.pendingTargetId = '';
    this.isGenerating = false;
  }

  private isActive(requestId: number, targetId: string): boolean {
    return this.activeRequestId === requestId && this.activeTargetId === targetId && this.isGenerating;
  }

  private cancelFlush(): void {
    if (this.flushTimer !== null) {
      clearTimeout(this.flushTimer);
      this.flushTimer = null;
    }
  }

  private persistMessages(sessionId: string = this.sessionId, messages: ChatMessage[] = this.messages): void {
    if (this.persistTimer !== null) {
      clearTimeout(this.persistTimer);
      this.persistTimer = null;
    }
    try {
      this.sessions.replaceMessages(sessionId, messages);
    } catch (e) {
      // 自定义同步存储失败不能阻断请求清理或定时器；内存消息保留供显式重试。
      const payload: ErrorPayload = { message: `Session persistence failed: ${e}` };
      this.events.emit(ChatEventType.STORAGE_ERROR, sessionId, '', payload);
    }
  }

  private schedulePersist(): void {
    if (this.persistTimer !== null) {
      return;
    }
    this.persistTimer = setTimeout(() => {
      this.persistTimer = null;
      this.persistMessages();
    }, 500);
  }
}
