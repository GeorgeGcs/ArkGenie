import { ChatMessage, MessageStatus } from '@arkgenie/core';
import { ComponentCatalog } from '@arkgenie/genui';
import { ChatContentParser } from './ChatContentParser';

interface CachedContent {
  generation: number;
  catalog?: ComponentCatalog;
  parser: ChatContentParser;
}

/** 按消息对象保留卡片输入，列表回收或切换会话后可在当前视图内恢复。 */
export class ChatCardCache {
  private parsers: WeakMap<ChatMessage, CachedContent> = new WeakMap();

  get(message: ChatMessage, catalog?: ComponentCatalog): ChatContentParser {
    let entry = this.parsers.get(message);
    if (!entry || entry.catalog !== catalog || entry.generation !== message.generation || message.status === MessageStatus.SENDING) {
      entry = { generation: message.generation, catalog, parser: new ChatContentParser(catalog) };
      this.parsers.set(message, entry);
    }
    return entry.parser;
  }
}
