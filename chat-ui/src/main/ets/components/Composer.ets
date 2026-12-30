/** 语音和附件按钮默认隐藏，由宿主提供对应事件处理。 */

import { ChatTheme } from '../theme/ChatTheme';
import { submitComposerDraft } from './ComposerSubmission';

@ComponentV2
export struct Composer {
  @Param isGenerating: boolean = false;
  @Param inputEnabled: boolean = true;
  @Param draftKey: Object | undefined = undefined;
  @Param theme: ChatTheme = ChatTheme.default();
  @Param placeholder: string = '给 ArkGenie 发送消息';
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
  private drafts: WeakMap<Object, string> = new WeakMap();
  private activeKey?: Object;

  aboutToAppear(): void {
    this.activeKey = this.draftKey;
  }

  @Monitor('draftKey')
  switchDraft(): void {
    if (this.activeKey === this.draftKey) { return; }
    if (this.activeKey) { this.drafts.set(this.activeKey, this.inputText); }
    this.activeKey = this.draftKey;
    this.inputText = this.activeKey ? (this.drafts.get(this.activeKey) ?? '') : '';
  }

  @Builder
  accessory(icon: Resource, label: string, action: () => void): void {
    Button({ type: ButtonType.Circle }) {
      SymbolGlyph(icon).fontSize(21).fontColor([this.theme.controlColor])
    }
    .width(38).height(38)
    .backgroundColor(Color.Transparent)
    .accessibilityText(label)
    .enabled(this.inputEnabled)
    .onClick(action)
  }

  build() {
    Row() {
      Row({ space: 4 }) {
        if (this.enableVoice) {
          this.accessory($r('sys.symbol.mic'), '语音', () => this.onVoice())
        }
        if (this.enableAttachment) {
          this.accessory($r('sys.symbol.paperclip'), '添加附件', () => this.onAttachment())
        }
        TextArea({ text: $$this.inputText, placeholder: this.placeholder })
          .enabled(this.inputEnabled)
          .layoutWeight(1)
          .constraintSize({ minHeight: 40, maxHeight: 120 })
          .fontSize(this.theme.fontSize)
          .fontColor(this.theme.assistantTextColor)
          .placeholderColor(this.theme.hintTextColor)
          .backgroundColor(Color.Transparent)
          .padding({ left: this.enableVoice || this.enableAttachment ? 2 : 10, right: 6, top: 9, bottom: 9 })
          .maxLength(20000)
          .enterKeyType(this.submitOnEnter ? EnterKeyType.Send : EnterKeyType.NEW_LINE)
          .onSubmit(() => {
            if (this.submitOnEnter) {
              this.handleSend();
            }
          })

        if (this.isGenerating) {
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.square_fill')).fontSize(15).fontColor([this.theme.userTextColor])
          }
          .width(38).height(38)
          .backgroundColor(this.theme.userBubbleColor)
          .accessibilityText('停止生成')
          .onClick(() => { this.onStop(); })
        } else {
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.arrow_up')).fontSize(21).fontWeight(FontWeight.Bold)
              .fontColor([this.inputText.trim().length > 0 ? this.theme.userTextColor : this.theme.hintTextColor])
          }
          .width(38).height(38)
          .backgroundColor(this.inputText.trim().length > 0 ? this.theme.userBubbleColor : this.theme.codeBlockBackground)
          .enabled(this.inputEnabled && this.inputText.trim().length > 0)
          .accessibilityText('发送')
          .onClick(() => {
            this.handleSend();
          })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Bottom)
      .padding({ left: 7, right: 7, top: 6, bottom: 6 })
      .borderRadius(26)
      .backgroundColor(this.theme.assistantBubbleColor)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 8, bottom: 10 })
    .backgroundColor(this.theme.composerBackground)
  }

  private handleSend(): void {
    if (!this.inputEnabled) { return; }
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
