# API 概览

## Core

- `ChatController`：发送、停止、重试、重新生成和会话切换。
- `ChatTransport`：统一传输接口，内置 `MockTransport`、`SseTransport` 和 `OpenAiCompatibleProvider`。
- `SessionManager`：多会话生命周期管理，使用 `SessionStore` 或 `JsonSessionStore` 接入宿主持久化。
- `PreferencesSessionStore`：HarmonyOS Preferences 适配，支持合并写入、显式 `flush()`、分块快照及失败重试。参见 [持久化指南](./storage.md)。
- `ChatEventBus`：发送、增量、完成、取消、错误和工具调用事件。

`new MockTransport(intervalMs, reply)` 可传入 `(request: ChatRequest) => string` 生成离线回复。自定义文本每次发送至多 32 个 Unicode 码点，省略回调时保留内置示例。

### 发送接收结果与存储错误

`send(text)` / `sendWithAttachments(text, attachments)` 返回 `boolean`：空白输入、正在生成或 `inputEnabled=false` 时返回 `false`，不接收消息；返回 `true` 表示已接收，不代表网络请求成功。原有不使用返回值的调用方式保持兼容。

Controller 内部同步 `SessionStore.save()` 失败通过 `ChatEventType.STORAGE_ERROR`（`storage.error`）上报，payload 的 `message` 包含错误信息；它不改变模型回复状态，也不会阻断停止/完成/错误清理。内存消息保留，宿主修复存储后可调用 `controller.persistCurrent()` 重试。此接口同样通过事件报告同步存储错误，不向调用者重抛。Preferences 异步落盘错误仍通过该适配器的 `onError` 与 `flush()` 报告。

### 上下文和历史重试

默认发送最近 20 轮、历史正文约 32000 字符的上下文，可通过以下接口调整：

```ts
controller.setContextPolicy({ maxRounds: 10, maxCharacters: 16000 });
```

轮次从用户消息开始，裁剪保留完整轮次，不会删除本地历史。字符数不是 token 数；最新一轮和 system prompt 始终保留，因此这不是请求总长度的硬上限。

`retry(id)` 重试历史回复时只使用该回复之前的上下文。后续消息保留在本地，不会自动重算，也不会参与本次重试。

### SSE 和工具调用

`SseTransport` 默认按空行分隔事件，多行 `data:` 合并为一个以换行连接的 payload。支持 LF、CRLF、CR、开头的 BOM、注释、`event` 和 `id` 字段；字段值只移除冒号后的一个空格。EOF 不会提交缺少空行的事件。

原来按每条 `data:` 行发送 JSON 的网关应修正事件分隔，或显式设置 `eventMode: 'line'`。这一选项也可传给 `OpenAiCompatibleProvider`，该模式不合并多行数据。

`SseOptions.onEvent` 可读取解析后的 `{ id, event, data }`，不包含 `[DONE]`。事件 ID 仅描述当前事件，不自动发送 `Last-Event-ID`。注册该回调后，一旦向回调交付事件，也不再自动重试。单独使用 `SseParser` 时通过 `feed()` 输入解码文本、`end()` 结束，`reset()` 丢弃待处理状态。

`maxBufferCharacters` 限制单行及单个事件的数据缓冲，默认 1048576 个 UTF-16 单元；Transport 和 Provider 均可配置。超限、payload 解析错误及服务端 `error` 事件会终止请求并通知 `onError`。OpenAI JSON 错误响应和 `content_filter` 结束原因也会报错。

`reconnectAttempts` 只对尚未输出文本或工具调用的请求生效。已有输出后断线会报错并保留部分回复，由用户重试；不会重新提交 POST 后把两次生成拼接起来。HTTP 408、429 和 5xx 可重试，其他 HTTP 错误直接失败。

有效的 `retry:` 字段可设置下一次重试间隔，最大 30000ms；它不改变重试次数，也不会恢复已收到内容的 POST 请求。

OpenAI 兼容 Provider 按工具调用 `index` 聚合交错分片。`streaming` 事件的 `arguments` 是累计 JSON 字符串；正常收尾后，`done` 事件的 `arguments` 为解析后的 JSON 值。参数 JSON 不完整时发出错误，不发送工具完成事件。宿主应只在 `done` 后校验参数并决定是否执行工具。

## Chat UI

- `ChatView` 展示消息列表和输入框。没有消息时可以传 `emptyBuilder` 自定义首页。未传时仍使用 `suggestedPrompts` 或空列表。
- `MarkdownRenderer`：支持块级排版和基础行内样式。代码围栏支持反引号和波浪线，关闭符必须同类且不短于开启符。行内代码匹配相同长度的反引号，内部保留 Markdown 标记。
- `MarkdownInlineParser` 输出原生文本片段，包含 `text`、`bold`、`italic`、`code`、`href` 等信息。`image` 是图片地址，`note` 是脚注键，`citation` 是宿主来源的序号。
- `Composer` 随输入内容增高，达到上限后可在输入框内滚动。语音和附件由宿主提供事件处理。

`ChatTheme.reading()` 让助手回复占满可用宽度，Markdown 正文与交互卡片分开展示。`ChatTheme.default()` 和 `ChatTheme.dark()` 继续使用气泡布局。`emptyBuilder` 和阅读主题可分别接入，示例见源码 `entry/src/main/ets/pages/Index.ets`。

`Composer` 的键盘与按钮提交共用生成中保护，忙碌时保留草稿。`ChatView` 使用 Controller 的接收结果，只在消息被接收后清空输入，即使界面的忙碌状态更新尚未生效也不会丢稿。直接使用 `Composer` 的宿主可提供 `trySend: (text: string) => boolean`；该接口替代 `onSend`，返回 `false` 保留草稿。未提供 `trySend` 时继续使用旧 `onSend`，其正常返回视为接收成功，同步抛错不会清空输入。

消息列表使用 ArkUI `Repeat.virtualScroll()`，流式内容变化时跟随底部；用户向上滚动后暂停跟随，到达底部或切换会话后恢复。原生 Markdown 按块分组，离屏后保留测量高度、代码展开状态和表格横向偏移。追加普通段落时扫描新增文本，长表复用已确认的表头和数据行。截断、改写或遇到可能改变结构的标记时重新解析相关部分。

`MarkdownRenderer.onLink(url)` 和 `ChatView/MessageList/MessageBubble.onLink(messageId, url)` 把链接交给宿主处理。只向宿主报告 HTTP、HTTPS 和 mailto 目标，不自动打开网址。原生模式支持嵌套强调、带标题链接、尖括号网址或邮箱、引用式链接、图片说明及脚注。支持的语法是 CommonMark 的子集，不执行 HTML。

行内解析超过 131072 个 UTF-16 单元时按纯文本显示，嵌套样式深度限制为 16。流式预览只处理正在输入的末行。末行超过 8192 个 UTF-16 单元或位于表格、代码围栏内时，保留原文。

### 来源与脚注

在 `ChatView` 或 `MessageList` 上提供 `referencesFor(message)`，返回当前消息对应的 `MessageReference[]`。正文用 `[ref_1]` 指向第一条来源，点编号时 `onQuote(messageId, reference)` 收到宿主提供的对象。序号从 1 开始，没有对应来源的编号保留原文。独立使用 `MessageBubble` 时直接传 `references`。可参考[离线来源问答](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/ets/pages/Index.ets)。

同一条消息里的 `[补给点](#补给点)` 可以跨卡片跳到「补给点」标题。标题按 GitHub 的规则生成片段标识，重名按出现顺序追加 `-1`、`-2`。片段链接只在当前消息里解析，不会传给 `onLink`。短注释用弹窗显示，超过 100 个字符或包含换行的脚注可以跳到定义处，点「返回原处」回到阅读位置。

普通文内注释写成 `[^stop]`，下方用 `[^stop]: 此处停留 15 分钟` 定义。注释按引用顺序编号。流式回复中可以先看到编号，收到定义后再点击查看正文。回复结束仍缺少定义时，显示原始标记。文档链接用 `[路书][guide]` 和 `[guide]: https://example.org/guide` 配对。定义可以在同一回复后面的 Markdown 段出现，重复定义保留第一条。脚注、文档链接和宿主来源各自独立，卡片 JSON 不参与收集。

`allowMarkdownImage(url)` 控制 Markdown 图片，默认拒绝。原生模式显示替代文字，获准后可以点开 HTTPS 预览。独立使用 `MarkdownRenderer`、`RichMarkdown` 时传 `allowImage`。宿主还可以分别设置 `allowCardImage` 和 `allowMedia`，控制卡片里的图片与音视频。

### 对话卡片

`ChatView`、`MessageList` 和 `MessageBubble` 都提供以下选项。

| 参数 | 默认值 | 用法 |
| --- | --- | --- |
| `enableCards` | `false` | 在助手回复中识别 `a2ui` 围栏和 `MessageContentType.CARD` |
| `cardCatalog` | `undefined` | 宿主可注册[叶组件](./a2ui.md#自定义叶组件)和[网格与滑块](./a2ui.md#可交互网格)，默认只使用内置组件 |
| `onCardAction` | 空回调 | 接收 `(messageId, action, controller)`，用本次回调的控制器更新卡片 |
| `allowMarkdownImage` | 全部拒绝 | 审核 Markdown 正文及卡片内 Markdown 的 HTTPS 图片 |
| `allowMedia` | 全部拒绝 | 为 `Video`、`AudioPlayer` [授权或映射离线资源](./a2ui.md#音视频播放) |
| `onMarkdownCopy` | 空回调 | 收到 `(messageId, kind, text)`，用于局部复制成功后的通知 |
| `allowCardImage` | 全部拒绝 | 为 `Image` 组件审核 HTTPS 地址 |
| `markdownBuilder` | `nativeMarkdown` | 同时用于助手正文和卡片中的 Markdown |
| `showMessageActions` | `true` | 分别传入 `onCopy`、`onForward`、`onDelete` 才显示对应操作 |
| `showFeedback` | `true` | 传入 `onFeedback` 后显示赞和踩 |

在 `ChatView` 或 `MessageList` 上设置 `feedbackFor` 可按消息回显 `up` 或 `down`。单独使用 `MessageBubble` 时传 `feedback`。下面的页面只接入复制和反馈。反馈保存在当前页面，点击同一项可撤回。

```ts
import { pasteboard } from '@kit.BasicServicesKit';
import { ChatController, ChatMessage, MockTransport } from '@arkgenie/core';
import { ChatView } from '@arkgenie/chat-ui';

@Entry
@ComponentV2
struct Index {
  private controller: ChatController = new ChatController(new MockTransport());
  @Local private votes: Map<string, string> = new Map();
  @Local private notice: string = '';

  private async copy(text: string): Promise<void> {
    try {
      await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text));
      this.notice = '已复制';
    } catch (error) {
      this.notice = '复制失败';
    }
  }

  build() {
    Column() {
      if (this.notice) { Text(this.notice).padding(8) }
      ChatView({
        controller: this.controller,
        suggestedPrompts: ['介绍一下 ArkGenie'],
        onCopy: (_id: string, text: string) => { this.copy(text); },
        feedbackFor: (message: ChatMessage) => this.votes.get(message.id) ?? '',
        onFeedback: (id: string, vote: string) => {
          if (this.votes.get(id) === vote) { this.votes.delete(id); }
          else { this.votes.set(id, vote); }
        }
      }).layoutWeight(1)
    }.width('100%').height('100%')
  }
}
```

同一 `ChatView` 内，输入框按会话对象临时保存未发送的草稿。`controller.inputEnabled = false` 会禁用编辑和发送，仍可停止正在生成的回复。草稿不写入会话快照。

原生 Markdown 支持只读任务列表和带对齐标记的表格。表格最多 24 列、1024 个单元格，超出的内容保留为文本。表格内的转义竖线和配对行内代码中的竖线不会拆列。需要可操作的清单时，使用 [卡片](./a2ui.md) 的 `CheckBox`。

### 流式 Markdown

原生解析器在围栏起始行换行后只扫描新增代码。收到结束标记时会暂时闭合，若新字符使它变成普通代码行，则恢复为正文。替换或截断原文后重新解析。

`MarkdownRenderContext.content` 始终保存当前 Markdown 段原文。`streaming` 表示该段正在追加，`preview` 是给渲染器的临时文本。未闭合的行内代码、强调和删除线可先显示样式，未接收完的链接暂时只显示标签。生成结束或取消后，`preview` 与 `content` 相同。复制消息、会话快照和卡片解析使用原文。

自定义渲染器可以读取 `context.preview`，也可以直接调用 `new MarkdownPreview().render(source, streaming)`。对同一段反复调用时，复用实例可保留解析缓存。

原生渲染器还识别下划线式标题、分隔线、删除线和带运算符的简单行内算式。代码围栏的结束行收到换行符后即可复制，最后一行没有换行符时等到本段结束。超过 14 行的代码可展开和收起，复制始终取完整代码。点「横滑」查看未换行的代码，点「全屏」放大阅读。点击复制才会写入系统剪贴板。原生表格可以水平滚动，宽表可放大阅读。渲染完成后，长按段内文字可使用系统选区。

`onMarkdownCopy(messageId, kind, text)` 在库写入系统剪贴板成功后通知宿主。`code` 是代码正文，`table` 是表格 Markdown，`tsv` 是以制表符分隔的单元格，`selection` 是增强模式选区文本。宿主无需重复写入或提示。原生系统选区由操作系统处理。整条消息的复制按钮仍走 `onCopy`，需要宿主自行处理。

「复制到表格」使用解析后的单元格文本，保留转义的竖线，将制表符与换行转成可见的转义序列。带公式前缀的单元格会加前导单引号。需要原始标记时使用「复制表格」。

### 增强 Markdown

宿主可额外依赖 `"@arkgenie/rich-markdown": "file:../rich-markdown"`。该模块使用 `@luvi/lv-markdown-in` 3.4.8 及其公式和高亮依赖。只用 `chat-ui` 时无需引入这些包。

```ts
import { ChatView, MarkdownRenderContext } from '@arkgenie/chat-ui';
import { RichMarkdown } from '@arkgenie/rich-markdown';

@Builder
function richMarkdown(context: MarkdownRenderContext): void {
  RichMarkdown({
    slot: context.slot, content: context.preview, streaming: context.streaming, identity: context.identity,
    theme: context.theme, references: context.references, onCitation: context.onCitation,
    onLink: context.onLink, onCopied: context.onCopied, allowImage: context.allowImage
  })
}

const rich: WrappedBuilder<[MarkdownRenderContext]> = wrapBuilder(richMarkdown);

// 在已持有 ChatController 的页面 build() 中使用
ChatView({ controller: this.controller, markdownBuilder: rich, enableCards: true })
```

增强模式使用 `lv-markdown-in` 的后台解析、按需渲染、公式和语法高亮。表格可以放大与复制。内容接收完成且当前 Markdown 段至少有 120 个 UTF-16 单元时，点「选择文字」可在独立弹层里跨段选取。长文按完整块分页，选区限于当前页，不跨越卡片。关闭弹层后继续在原位置阅读。

HTML 网页预览和预览脚本关闭。Mermaid 默认为关闭，可通过 `enableMermaid` 打开严格模式。遇到 `$rawfile(`、未获准的普通图片、引用定义或脚注时，相关段落可切换到原生渲染。渲染失败也会回退，并触发 `onError(code, message)`。传入 `identity` 后新消息或重新生成的内容可重新尝试增强渲染。

`wrapCode` 默认开启。`onStage(stage)` 可观察增强段的 `parseStart`、`parseEnd`、`prepareStart`、`renderStart`、`complete` 和 `fail`。一次回复可能包含多个增强段。`complete` 是渲染器的提交结果，图片、公式和高亮可能稍后就绪。

同一 Markdown 段按块合并为连续区域。长文有合适的章节边界时，优先显示开头的完整章节。遇到脚注、未获准的图片、需要定位的标题或未闭合的围栏时，仅相关区域使用原生排版。相邻列表项和连续引用保持在一起。超过 16 个交替区域时，该 Markdown 段统一使用原生渲染。传递 `slot`、`identity` 和 `references` 可保留分段位置与跨卡片引用。

## GenUI

- `new ComponentCatalog('1.0')` 选择 [Basic 1.0](./a2ui.md#选定协议版本)，默认仍为 v0.9。`A2uiTheme.dark()` 提供深色卡片，`A2uiSurfaceView.textBuilder` 可接收 `chat-ui` 导出的 `cardTextBuilder`。

- `A2uiClient.capabilities(catalog?)` 返回支持的组件、命令、校验和格式化函数。`instruction(events, catalog?)` 生成可选的模型指令。`actionMessage(action)` 编码按钮事件。详见[表单校验和事件](./a2ui.md#表单校验和事件)。
- `ComponentCatalog.registerComponent(type, builder, allowedProps)` 注册宿主提供的 ArkUI 叶组件。传入同一个目录给 `ChatView.cardCatalog`、`new ChatContentParser(catalog)` 或 `new A2uiRendererController(catalog)`。
- `ComponentCatalog.registerGrid()` 和 `registerSlider()` 分别注册 `CustomGrid` 和 `CustomSlider`。只注册一个时，另一个仍不可用。
- `A2uiRendererController` 用 `openModal` 和 `dismissModal` 打开、关闭弹窗。`submit` 接收宿主的异步处理函数，`isSubmitting`、`submitError` 和 `cancelSubmit` 分别用于读取状态、查看错误和丢弃回调。参见[确认与异步提交](./a2ui.md#确认与异步提交)。
- `A2uiCardStream` 逐段接收单张卡片的 JSON 或 JSONL，`end()` 成功后可读取 `controller`、`surfaceId` 和 `deleted` 并放开交互。
- `A2uiStream` 对分片文本分帧，`A2uiParser` / `A2uiValidator` 解析并校验消息。
- `ChatContentParser` 由 `chat-ui` 导出，拆分对话中的 Markdown 和卡片。用法和限制见 [消息格式](./a2ui.md)。
- `A2uiSurfaceStore`：应用 Surface 增量操作。
- `A2uiRendererController` / `A2uiSurfaceView`：渲染目录中的组件并回传动作。
