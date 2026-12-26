/** OpenAI Chat Completions 流式协议适配。 */

import { ChatRequest, ChatTask, ChatTransport, StreamCallbacks, ToolCall } from '../transport/ChatTransport';
import { SseTransport } from '../transport/SseTransport';

export interface OpenAiCompatibleConfig {
  /** 例如 https://api.deepseek.com/v1/chat/completions */
  baseUrl: string;
  apiKey: string;
  model: string;
  /** 额外请求参数（temperature 等），JSON 片段，可选 */
  extraBody?: Record<string, Object>;
  reconnectAttempts?: number;
  reconnectDelayMs?: number;
  heartbeatTimeoutMs?: number;
  eventMode?: 'event' | 'line';
  maxBufferCharacters?: number;
}

interface DeltaChoice {
  delta?: DeltaContent;
  finish_reason?: string | null;
}

interface DeltaContent {
  content?: string;
  tool_calls?: ToolCallDelta[];
}

interface ToolCallFunctionDelta {
  name?: string;
  arguments?: string;
}

interface ToolCallDelta {
  index?: number;
  id?: string;
  function?: ToolCallFunctionDelta;
}

interface StreamChunk {
  choices?: DeltaChoice[];
  error?: ProviderError;
}

interface ProviderError {
  message?: string;
}

function parseChunk(payload: string): StreamChunk {
  const chunk = JSON.parse(payload) as StreamChunk;
  if (chunk === null || typeof chunk !== 'object' || Array.isArray(chunk)) {
    throw new Error('Expected a chat completion object');
  }
  if (chunk.error !== undefined) {
    const message = chunk.error === null ? undefined : chunk.error.message;
    throw new Error(typeof message === 'string' ? message : 'Model service returned an error');
  }
  if (chunk.choices && chunk.choices.length > 0 && chunk.choices[0].finish_reason === 'content_filter') {
    throw new Error('Model response was blocked by content filtering');
  }
  return chunk;
}

export class OpenAiCompatibleProvider implements ChatTransport {
  private config: OpenAiCompatibleConfig;

  constructor(config: OpenAiCompatibleConfig) {
    this.config = config;
  }

  send(request: ChatRequest, callbacks: StreamCallbacks): ChatTask {
    const config = this.config;
    // 聚合状态限定在单个请求内。
    const pending = new Map<number, ToolCall>();
    const sse = new SseTransport({
      url: config.baseUrl,
      headers: {
        'Authorization': `Bearer ${config.apiKey}`
      },
      buildBody: (request: ChatRequest): string => {
        const body: Record<string, Object> = {
          'model': request.model ?? config.model,
          'stream': true,
          'messages': request.messages
        };
        if (config.extraBody) {
          const keys = Object.keys(config.extraBody);
          for (const k of keys) {
            body[k] = config.extraBody[k];
          }
        }
        return JSON.stringify(body);
      },
      parsePayload: (payload: string): string | null => {
        const chunk = parseChunk(payload);
        const choices = chunk.choices;
        if (!choices || choices.length === 0) {
          return null;
        }
        const delta = choices[0].delta;
        if (!delta || delta.content === undefined) {
          return null;
        }
        return delta.content;
      },
      parseToolCalls: (payload: string): ToolCall[] => {
        const chunk = parseChunk(payload);
        const delta = chunk.choices && chunk.choices.length > 0 ? chunk.choices[0].delta : undefined;
        const calls = delta === undefined ? undefined : delta.tool_calls;
        if (!calls || calls.length === 0) {
          return [];
        }
        const updates: ToolCall[] = [];
        for (const call of calls) {
          const index = call.index ?? 0;
          if (!Number.isSafeInteger(index) || index < 0) { throw new Error('Invalid tool call index'); }
          const previous = pending.get(index);
          const tool: ToolCall = {
            name: (previous?.name ?? '') + (call.function?.name ?? ''),
            callId: call.id ?? previous?.callId,
            arguments: String(previous?.arguments ?? '') + (call.function?.arguments ?? ''),
            status: 'streaming'
          };
          pending.set(index, tool);
          updates.push(tool);
        }
        return updates;
      },
      reconnectAttempts: config.reconnectAttempts,
      reconnectDelayMs: config.reconnectDelayMs,
      heartbeatTimeoutMs: config.heartbeatTimeoutMs,
      eventMode: config.eventMode,
      maxBufferCharacters: config.maxBufferCharacters
    });
    const wrapped: StreamCallbacks = {
      onChunk: callbacks.onChunk,
      onError: callbacks.onError,
      onToolCall: callbacks.onToolCall,
      onComplete: (fullText: string): void => {
        const completed: ToolCall[] = [];
        try {
          for (const tool of pending.values()) {
            completed.push({
              name: tool.name,
              callId: tool.callId,
              arguments: JSON.parse(String(tool.arguments || '{}')) as Object,
              status: 'done'
            });
          }
        } catch (e) {
          callbacks.onError(new Error('Invalid tool call arguments JSON'));
          return;
        }
        if (callbacks.onToolCall) {
          for (const tool of completed) { callbacks.onToolCall(tool); }
        }
        callbacks.onComplete(fullText);
      }
    };
    return sse.send(request, wrapped);
  }
}
