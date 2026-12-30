import { ChatMessage, MessageStatus } from '@arkgenie/core';
import { ChatContentParser } from './ChatContentParser';

interface CachedContent {
  generation: number;
  parser: ChatContentParser;
}

/** 按消息对象保留卡片输入，列表回收或切换会话后可在当前视图内恢复。 */
export class ChatCardCache {
  private parsers: WeakMap<ChatMessage, CachedContent> = new WeakMap();

  get(message: ChatMessage): ChatContentParser {
    let entry = this.parsers.get(message);
    if (!entry || entry.generation !== message.generation || message.status === MessageStatus.SENDING) {
      entry = { generation: message.generation, parser: new ChatContentParser() };
      this.parsers.set(message, entry);
    }
    return entry.parser;
  }
}
