# ArkGenie

HarmonyOS 原生对话组件库。在同一条流式回复中显示 Markdown、数学公式和可交互的 ArkUI 卡片。

[快速接入](docs/guide/quick-start.md) · [Markdown 渲染](docs/guide/api.md#增强-markdown) · [动态卡片协议](docs/guide/a2ui.md) · [运行示例](#运行示例)

| 原生排版 | 增强排版 | 动态双卡 |
| :---: | :---: | :---: |
| [![原生 Markdown 显示三列表格、任务清单和代码块](docs/images/markdown-native.jpeg)](docs/images/markdown-native.jpeg) | [![增强模式显示行内公式和 TypeScript 语法高亮](docs/images/markdown-rich.jpeg)](docs/images/markdown-rich.jpeg) | [![SSE 分片接收的清单和车次卡片分别记录用户选择](docs/images/chat-cards.jpeg)](docs/images/chat-cards.jpeg) |
| 表格与任务 | 公式与高亮 | 清单与车次 |

## 动态生成 UI

服务端只下发组件和数据。用户切换页签、勾选偏好或点击按钮时，应用通过 `onCardAction` 收到事件，可以直接更新原卡片。

| 路线对比 | 偏好推荐 | 清单回写 |
| :---: | :---: | :---: |
| [![路线对比页签，表格展示两条路线的里程](docs/images/route-compare.jpeg)](docs/images/route-compare.jpeg) | [![切换到出发提醒，勾选看湖、登高、拍照并获得推荐](docs/images/route-result.jpeg)](docs/images/route-result.jpeg) | [![徒步清单的三项装备全部勾选，检查结果已更新](docs/images/packing.jpeg)](docs/images/packing.jpeg) |

以上为 HarmonyOS 6.0.2（API 22）手机模拟器截图，点击可看原图。双卡片示例使用本地 SSE 服务，其余示例可离线运行。

## 组件模块

| 模块 | 用途 |
| --- | --- |
| `@arkgenie/core` | 消息状态、SSE 传输、OpenAI 兼容接口、会话存储和事件订阅 |
| `@arkgenie/chat-ui` | 消息列表、输入框、原生 Markdown、对话卡片和主题 |
| `@arkgenie/genui` | A2UI v0.9 消息子集、本地 `op` 操作、数据绑定和 ArkUI 渲染 |
| `@arkgenie/rich-markdown` | 可选的 `lv-markdown-in` 适配器，提供公式、代码高亮和长文懒加载 |
| `entry` | 示例应用，默认使用本地 Mock 数据 |

## 环境

- DevEco Studio 6.x，工程 `modelVersion` 为 `26.0.0`。
- 当前配置：`compatibleSdkVersion: 6.0.0(20)`，`targetSdkVersion: 26.0.0`。
- 主机测试使用 Node.js 22+；它与设备端运行环境无关。

## 运行示例

在 DevEco Studio 中打开仓库根目录，同步依赖后运行 `entry` 模块。默认使用本地回复，无需网络或 API Key。

- 点「徒步清单」勾选装备，或点「查车次」切换班次并选择出发时间。
- 点「比路线」切换页签、组合偏好，查看卡片内更新的推荐。
- 点「徒步安排」查看表格、任务项和公式。点标题栏的 Markdown 开关可对比两种渲染器。

还可以查看[车次选择](docs/images/train.jpeg)和 [AGenUI 航班样例](docs/images/flight.jpeg)的渲染效果。航班样例来自 [AGenUI](https://github.com/AGenUI/AGenUI/tree/66333730bdd934694caa99bc3c42fa0796438bf7/samples/protocols/flight-schedule)，通过本地 SSE 接口送入，页面数据仅供演示。

设备安装需要在 DevEco Studio 中配置本机签名。仓库的 `build-profile.json5` 不含签名材料，`build-profile.local.json5` 已被 Git 忽略；本地文件不会自动合并到构建配置中。

## 接入应用

可以使用源码或[本地 HAR](docs/guide/quick-start.md#使用本地-har)。以下为源码依赖，路径按宿主工程位置调整。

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
      enableCards: true,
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
- 原生 Markdown 支持标题、引用、列表、只读任务项、表格、代码围栏、基础行内样式和链接。`onLink` 将网址交给宿主。公式和代码高亮可通过 [增强渲染器](docs/guide/api.md#增强-markdown) 接入。
- 默认会话存储为内存。`PreferencesSessionStore` 提供本地持久化，宿主也可实现 `SessionStore`。
- 语音、附件、引用和反馈提供 UI 事件接口；录音、文件选择、上传及业务处理由宿主接入。
- `enableCards` 默认关闭。打开后，助手回复可以混排 Markdown 和多个 `a2ui` 代码块。每个代码块独立维护组件和数据，解析失败时显示原文。参见 [生成式 UI](docs/guide/a2ui.md)。
- 卡片支持列表模板、表单回写、页签、单选和多选。`onCardAction` 将动作交给宿主，库不执行远端脚本，也不会自动发起业务请求。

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
