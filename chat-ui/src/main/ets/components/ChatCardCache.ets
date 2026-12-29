import { ChatMessage, MessageStatus } from '@arkgenie/core';
import { ChatContentParser } from './ChatContentParser';

/** 按消息对象保留卡片输入，列表回收或切换会话后可在当前视图内恢复。 */
export class ChatCardCache {
  private parsers: WeakMap<ChatMessage, ChatContentParser> = new WeakMap();

  get(message: ChatMessage): ChatContentParser {
    let parser = this.parsers.get(message);
    if (!parser || message.status === MessageStatus.SENDING) {
      parser = new ChatContentParser();
      this.parsers.set(message, parser);
    }
    return parser;
  }
}
