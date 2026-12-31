# Changelog

## [1.4.0] - 2027-01-01

- 增强 Markdown 升级到 `@luvi/lv-markdown-in` 3.4.8。脚注、引用式链接和受限图片按段处理，相邻公式与代码仍可使用增强排版。原生长文优先显示开头的完整段落。
- 新增标题目录、文内跳转和返回原处。代码块支持自动换行、横滑及全屏查看。表格保留原文复制，另可复制为 TSV。
- 卡片里的普通文字与按钮可用简单 Markdown。新增 `A2uiTheme`、窄屏布局和表单校验反馈。对话中默认继续使用 v0.9，`new ComponentCatalog('1.0')` 与 `new ComponentCatalog('v0.9.1')` 分别启用对应的消息子集。
- 新增「周末骑行计划」和「邀请函 1.0」。骑行用时可在分段、累计、占比和列表之间切换，`@ohos/mpchart` 仅由示例应用引入。发行包附原生、增强和完整示例三组配置。
- `onMarkdownCopy` 增加 `tsv` 类型。自定义增强渲染器应把 `context.slot` 和 `context.references` 一起传给 `RichMarkdown`，让多张卡片之间的标题与注释能定位到正确的段落。

## [1.3.0] - 2026-12-30

- 原生 Markdown 增加嵌套列表和引用、组合强调、引用式链接、脚注和图片说明。长文按可见区域渲染，流式表格复用已完成的行，纯文本段落按新增内容更新。
- 原生和增强模式均可复制完整代码、放大和复制表格。增强模式可跨段选取文字。`onMarkdownCopy` 通知宿主局部复制结果，整条消息仍使用 `onCopy`。
- 正文中的 `[ref_1]` 对应宿主提供的第一条来源。新增「来源问答」和「排版调试」，可编辑原文、单步回放，对照两种渲染器的显示效果。
- A2UI v0.9 增加 `regex` 校验、`Video` 和 `AudioPlayer`。`registerGrid()` 与 `registerSlider()` 启用自定义网格和双向滑块。正文和弹窗共用按钮时仅显示一个入口。
- `allowMarkdownImage`、`allowCardImage` 和 `allowMedia` 分别控制正文图片、卡片图片和音视频，均默认拒绝。「卡片调试」新增表单、短片、播客和网格模板。发行包内含离线语音和静音短片。

## [1.2.0] - 2026-12-30

- 支持 A2UI v0.9 `Modal`，通过文字或按钮打开弹窗。高铁示例可以换班、核对行程、模拟超时并重新提交。
- `A2uiRendererController.submit` 在同一张卡片上拦截重复提交，成功后回写数据。关闭弹窗或切换会话后，迟到的响应会被丢弃。
- 宿主可用 `ComponentCatalog.registerComponent` 注册 ArkUI 叶组件，限定可用属性，通过 `ChatView.cardCatalog` 在对话中启用。示例用 `FareBadge` 展示座席和票价。
- 首页增加「卡片调试」。可编辑 JSON 或 JSONL、预览结果并查看本地事件。三个模板分别保留草稿和上次有效预览。
- HAR 压缩包新增 Basic 弹窗消息、车次卡片和注册示例。聊天与调试页共用 `A2uiCardStream` 处理单张卡片的分片。

## [1.1.1] - 2026-12-30

- 发送、重试和重新生成在通知宿主前固定会话与请求上下文。回调同步停止或切换会话后，不再启动旧请求。
- 原生 Markdown 按追加片段读取代码围栏，支持跨片的缩进、换行和闭合标记。
- 卡片局部更新保留未替换控件的输入和校验提示。重新生成相同回复后清除旧卡片选择。
- 选择器校验选项、数量和重复值。报名支持单元素数组和旧字符串。发行包新增 A2UI Basic 预约示例。
- 输入草稿按会话隔离，输入框响应 `inputEnabled`。只显示已接入回调的消息操作，`feedbackFor` 可回显每条回复的反馈。

## [1.1.0] - 2026-12-27

### 2026-12-29 同版本更新
- 示例首页按 Markdown 和生成式 UI 分组，提供 8 个离线示例。可从历史记录继续对话，在同一条回复上切换原生与增强渲染。
- `ChatView` 增加 `emptyBuilder` 和可选的 `ChatTheme.reading()` 阅读主题。默认主题和深色主题保留气泡布局。
- 调整了表格、代码块、输入框和卡片控件的排版。在当前页面切换会话时保留每条消息的卡片输入。
- 更新示例 HAP、HAR 压缩包和 `SHA256SUMS`。已下载首版 1.1.0 的用户请重新下载并校验文件。

### Added
- Markdown 流式预览可临时补齐行内代码、强调和删除线，链接未收齐时只显示文字。原生代码块增加复制和长代码折叠。
- 动态卡片增加表单校验、密码遮罩、日期时间选择、列表内格式化和 `A2uiClient` 事件编码。
- 示例应用可离线体验报名校验、时间回写、双卡片和长代码。README 增加手机模拟器实拍。
- 新增发行脚本，校验四个 Release HAR 和示例 HAP，附带两套宿主依赖配置与 SHA-256 校验值。
- 对话支持多个 `a2ui` 代码块、增量渲染和动作回调。`enableCards` 默认关闭。
- 支持 A2UI v0.9 的四类消息和 17 种组件，包括列表模板、选择器、页签和表格。
- 原生 Markdown 增加表格及任务列表。可选的 `@arkgenie/rich-markdown` 接入公式和代码高亮。
- `MockTransport` 支持自定义回复函数。示例可离线体验清单、车次和路线选择。
- 移植 markdown-it 的代码跨度、转义和代码围栏规则。增加原生行内粗体、斜体和链接事件。
- 移植 jsonpointer 的路径解析与读写逻辑，支持 GenUI 属性绑定、局部数据更新和输入回写。更新前校验数据副本，拒绝操作保留原状态。
- GenUI 提供 Markdown 渲染插槽，示例复用聊天模块的 MarkdownRenderer。
- 移植 MIT 许可的 `eventsource-parser` 解析逻辑，提供 ArkTS `SseParser`。支持多行事件、混合换行、BOM、事件元数据、retry 间隔和缓冲上限，附带第三方版权声明。
- SSE 解析错误、服务端错误事件、OpenAI 错误响应和内容过滤结果通过错误回调报告。
- 默认最近 20 轮 / 32000 历史字符的上下文策略，可通过 `setContextPolicy()` 配置。保留最新轮次及 system prompt。
- 流式 UI 50ms 更新与快照 500ms 节流分离。提供 Controller `persistCurrent()` 主动同步缓冲文本。
- 基于 `Repeat.virtualScroll()` 的列表和流式滚动跟随。Markdown 稳定块标识及前缀解析缓存。
- `PreferencesSessionStore`：异步初始化、300ms 合并写入、显式 `flush()`、错误反馈和失败重试。
- 带版本与校验的分块快照、两个分区交替提交和前一快照恢复。恢复中断消息时保留文本并标记取消。
- `entry` 宿主生命周期接入 Preferences，会话恢复完成后加载页面，后台切换时保存。
- 流式与持久化回归测试，以及核心 TypeScript strict 检查。

### Changed
- 卡片图片默认关闭。已有应用如需显示远程图片，请用 `A2uiSurfaceView.allowImage` 或 `ChatView.allowCardImage` 放行所需 HTTPS 地址。
- SSE 默认按空行划分事件。省略空行的旧网关需配置 `eventMode: 'line'`。
- 整理代码注释、使用文档和构建环境说明。

### Fixed
- 修复不匹配的方括号串入下一条链接、表格分隔行与标题在流式输入时分类不稳定的问题。
- 移除示例应用 Release 配置中失效的混淆文件引用。
- GenUI 在写入前拒绝循环引用、过深或过大的组件图，拒绝更新保留原状态。渲染端增加防御性路径检查。
- Preferences 部分删除会话或消息后不再回退至含已删除历史的备份，提交失败仍可重试。
- Controller 先终结请求状态，并保证取消任务。同步存储异常通过 `storage.error` 报告，不阻断停止、完成或错误清理，回调重入切换会话不改变旧请求归属。
- 生成中键盘提交保留草稿。`send/sendWithAttachments` 返回接收结果，Composer 仅在接收成功后清空。
- GenUI 动作携带必需的 `surfaceId`，避免多 Surface 同名组件路由歧义。手动构造动作的宿主需补齐该字段。
- 历史消息重试不再携带后续问答。保留后续本地消息。
- SSE 隔离旧连接回调，仅在无输出时重试，避免重复拼接。修复多余 HTTP 客户端和异常路径资源清理。
- OpenAI 兼容 Provider 聚合并行工具调用参数分片，完整 JSON 校验后发出完成事件。
- Preferences 异常重抛使用明确 Error 类型，满足 ArkTS 编译要求。
- 流式内容在首次 50ms 刷写后停止更新、停止/出错时丢失缓冲尾部的问题。
- 请求结束或取消时清理刷写定时器，避免立即发送或重试受到旧请求定时器影响。
- 内存快照的嵌套 metadata 与调用方隔离，防止未保存的外部修改污染持久化快照。

## [0.2.0] - 2026-10

### Added
- `@arkgenie/core`
  - `SessionManager`、可插拔 `SessionStore` 和消息快照恢复
  - `ChatEventBus` 全链路事件：发送、增量、完成、取消、重试、错误、工具调用
  - 请求代次隔离，取消/迟到回调不会污染新请求
- `@arkgenie/chat-ui`
  - Markdown 渲染器（标题、列表、引用、代码块）
  - 消息列表和气泡组件
  - 多行 Composer、语音/附件可插拔入口
  - 引用来源、工具调用、赞/踩反馈事件
- `@arkgenie/genui`
  - A2UI JSON 解析、操作校验、属性白名单和 Surface 增量状态管理
  - 16 类内置组件及 `A2uiSurfaceView` ArkUI 渲染器
  - 生成式 UI 动作回传 Agent
- `demo`
  - A2UI 本地预览
  - `DemoConfig` 支持 Mock 与 OpenAI 兼容 Provider 切换

## [0.1.0] - 2026-10

### Added
- `@arkgenie/core`
  - 消息模型 `ChatMessage`（role/content/status/attachments）
  - 消息状态机：`sending → streaming → done / error / cancelled`
  - 传输抽象 `ChatTransport` + 通用 SSE 客户端 `SseTransport`
  - `MockTransport` 本地演示数据源
  - `OpenAiCompatibleProvider`：DeepSeek/Qwen/智谱等 OpenAI 兼容协议
  - `ChatController`：send / stop / retry / regenerate / clear，50ms 流式节流刷写
- `@arkgenie/chat-ui`
  - `ChatView` 整页对话组件
  - `MessageList` / `MessageBubble`（流式光标、失败重试、停止标记）
  - `Composer`（发送/停止切换）
  - `SuggestedPrompts` 建议问题
  - `ChatTheme` 主题 Token（default / dark）
- `@arkgenie/genui`
  - A2UI 消息类型与 `ComponentCatalog` 注册表
- `demo` 示例应用：默认使用 MockTransport
