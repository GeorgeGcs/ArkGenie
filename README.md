# ArkGenie

HarmonyOS ArkUI 对话组件库，提供流式消息、会话管理和声明式 UI 渲染。

| 模块 | 用途 |
| --- | --- |
| `@arkgenie/core` | 消息状态、SSE 传输、OpenAI 兼容接口、会话存储和事件订阅 |
| `@arkgenie/chat-ui` | 消息列表、输入框、Markdown、建议问题和主题 |
| `@arkgenie/genui` | A2UI 风格的消息解析、组件目录、Surface 状态和 ArkUI 渲染 |
| `entry` | 示例应用，默认使用本地 Mock 数据 |

## 环境

- DevEco Studio 6.x，工程 `modelVersion` 为 `26.0.0`。
- 当前配置：`compatibleSdkVersion: 6.0.0(20)`，`targetSdkVersion: 26.0.0`。
- 主机测试使用 Node.js 22+；它与设备端运行环境无关。

## 运行示例

在 DevEco Studio 中打开仓库根目录，同步依赖后运行 `entry` 模块。默认数据源为 `MockTransport`，无需网络或 API Key。

设备安装需要在 DevEco Studio 中配置本机签名。仓库的 `build-profile.json5` 不含签名材料，`build-profile.local.json5` 已被 Git 忽略；本地文件不会自动合并到构建配置中。

## 接入应用

目前使用源码或本地 HAR 集成。源码依赖示例，路径按宿主工程位置调整：

```json5
{
  "dependencies": {
    "@arkgenie/core": "file:../core",
    "@arkgenie/chat-ui": "file:../chat-ui",
    "@arkgenie/genui": "file:../genui"
  }
}
```

```ts
import { ChatController, MockTransport } from '@arkgenie/core';
import { ChatView } from '@arkgenie/chat-ui';

@Entry
@ComponentV2
struct Index {
  private controller: ChatController = new ChatController(new MockTransport());

  build() {
    ChatView({
      controller: this.controller,
      suggestedPrompts: ['如何接入模型服务？']
    })
  }
}
```

使用 OpenAI Chat Completions 兼容服务时，替换传输实例：

```ts
import { ChatController, OpenAiCompatibleProvider } from '@arkgenie/core';

const provider = new OpenAiCompatibleProvider({
  baseUrl: 'https://api.example.com/v1/chat/completions',
  apiKey: 'YOUR_API_KEY',
  model: 'your-model'
});
const controller = new ChatController(provider, '请用中文回答。');
```

宿主模块需要声明 `ohos.permission.INTERNET`。地址、凭据和模型由宿主提供。不要把生产 API Key 或签名材料提交到仓库。

## 功能与限制

- 支持发送、停止、重试、重新生成和多会话切换。重试历史回复时不携带后续问答，本地历史保留。
- 上下文默认保留最近 20 轮，历史正文预算为 32000 字符；最新一轮和 system prompt 始终保留。可通过 `setContextPolicy()` 调整。
- SSE 已收到正文或工具调用后不再自动重连，避免重复生成。工具参数分片聚合后以 `done` 事件通知宿主，工具执行由宿主处理。
- SSE 解析器移植自 `eventsource-parser`，支持多行事件、CR/LF/CRLF 分片和事件元数据。默认按空行结束事件，旧网关可配置 `eventMode: 'line'`。
- 消息列表使用 `Repeat.virtualScroll()`。用户向上滚动时暂停跟随，到达底部后恢复。
- Markdown 支持段落、标题、列表、引用、反引号/波浪线代码围栏，以及基础粗体、斜体、行内代码和链接。部分解析规则移植自 markdown-it；不提供完整 CommonMark、表格或 LaTeX 渲染。链接通过 `onLink` 交给宿主处理。
- 默认会话存储为内存。`PreferencesSessionStore` 提供本地持久化，宿主也可实现 `SessionStore`。
- 语音、附件、引用和反馈提供 UI 事件接口；录音、文件选择、上传及业务处理由宿主接入。
- `genui` 支持组件目录中的声明式操作，不执行远端脚本。支持的消息格式见 [生成式 UI](docs/guide/a2ui.md)，未声明兼容完整 A2UI 协议。
- GenUI 属性支持 JSON Pointer 数据绑定和路径更新，输入框会先回写绑定的数据，再发送 change 事件。Markdown 组件可通过 `markdownBuilder` 复用宿主已有的渲染器，示例使用 `MarkdownRenderer`。

## 文档与检查

- [快速开始](docs/guide/quick-start.md)
- [API 概览](docs/guide/api.md)
- [会话持久化](docs/guide/storage.md)
- [生成式 UI](docs/guide/a2ui.md)
- [测试说明](tests/README.md)

根目录运行主机检查：

```sh
npm install
npm test
npm run check:core
```

主机测试使用平台 API 替身，不验证 ArkUI 布局、设备生命周期或真实网络。工程已在本机 DevEco SDK 26 下完成未签名 HAP 构建；真机表现和 OHPM 发布尚未验证。

文档站源码位于 `docs/`，在该目录安装依赖后运行 `npm run docs:dev`。

## License

[Apache-2.0](LICENSE)

第三方代码的来源与许可证见 [Third-party notices](THIRD_PARTY_NOTICES.md)。
