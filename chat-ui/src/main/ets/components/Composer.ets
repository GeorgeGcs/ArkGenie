/** 语音和附件按钮默认隐藏，由宿主提供对应事件处理。 */

import { ChatTheme } from '../theme/ChatTheme';
import { submitComposerDraft } from './ComposerSubmission';

@ComponentV2
export struct Composer {
  @Param isGenerating: boolean = false;
  @Param theme: ChatTheme = ChatTheme.default();
  @Param placeholder: string = '给 ArkGenie 发送消息…';
  @Param enableVoice: boolean = false;
  @Param enableAttachment: boolean = false;
  @Param submitOnEnter: boolean = true;
  /** 可选的接收确认接口；提供时替代旧 onSend，返回 false 保留草稿。 */
  @Param trySend: ((text: string) => boolean) | undefined = undefined;
  @Event onSend: (text: string) => void = () => {
  };
  @Event onStop: () => void = () => {
  };
  @Event onVoice: () => void = () => {
  };
  @Event onAttachment: () => void = () => {
  };
  @Local private inputText: string = '';

  build() {
    Row({ space: 8 }) {
      if (this.enableVoice) {
        Text('🎙')
          .fontSize(20)
          .fontColor(this.theme.controlColor)
          .width(32)
          .height(36)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.onVoice();
          })
      }
      if (this.enableAttachment) {
        Text('📎')
          .fontSize(20)
          .fontColor(this.theme.controlColor)
          .width(32)
          .height(36)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.onAttachment();
          })
      }
      TextArea({ text: $$this.inputText, placeholder: this.placeholder })
        .layoutWeight(1)
        .height(76)
        .fontSize(this.theme.fontSize)
        .backgroundColor(this.theme.assistantBubbleColor)
        .borderRadius(14)
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        .maxLength(20000)
        .onSubmit(() => {
          if (this.submitOnEnter) {
            this.handleSend();
          }
        })

      if (this.isGenerating) {
        Button('停止')
          .height(42)
          .fontSize(14)
          .backgroundColor(this.theme.errorColor)
          .onClick(() => {
            this.onStop();
          })
      } else {
        Button('发送')
          .height(42)
          .fontSize(14)
          .backgroundColor(this.inputText.trim().length > 0 ? this.theme.userBubbleColor : '#C0C4CC')
          .enabled(this.inputText.trim().length > 0)
          .onClick(() => {
            this.handleSend();
          })
      }
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 8, bottom: 8 })
    .backgroundColor(this.theme.composerBackground)
  }

  private handleSend(): void {
    this.inputText = submitComposerDraft(this.inputText, this.isGenerating, (text: string): boolean => {
      const send = this.trySend;
      if (send !== undefined) {
        return send(text);
      }
      // 保持直接使用 Composer 的旧事件接口兼容；同步异常时也不会清空草稿。
      this.onSend(text);
      return true;
    });
  }
}
