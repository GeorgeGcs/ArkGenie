# 快速开始

## 运行示例

在 DevEco Studio 6.x 中打开仓库根目录并同步依赖。工程使用 SDK 26，最低兼容版本为 `6.0.0(20)`，具体配置见根目录 `build-profile.json5`。

选择 `entry` 模块运行。示例默认用 `MockTransport` 将本地回复分片发送，无需 API Key。

| 点选 | 可验证的行为 |
| --- | --- |
| 活动报名 | 直接提交先显示昵称提示，再输入昵称、选场次、勾选说明并确认，卡片显示本次选择 |
| 徒步清单 | 每勾选一项，已装好的件数随之变化 |
| 查车次 | 切换到 10:05，点选之后卡片显示相应的出发时间 |
| 比路线 | 切换页签、勾选不同偏好并生成推荐 |
| 徒步安排 | 查看 Markdown 表格、任务列表和公式，点标题栏切换增强与原生渲染 |

新对话底部还可以选「双卡片」「长代码」和「集合时间」。点「双卡片」后勾选装备，再切换车次，两个卡片的状态会分别保留。点「长代码」后切到原生模式，可展开、收起和复制完整代码。点「集合时间」可通过系统弹窗选择日期，再在卡片内调整返程时间。

五张示例卡片的 JSON 放在 `entry/src/main/resources/rawfile/cards/`。`DemoReplies.ets` 按提问选择回复，并在用户操作后更新当前卡片。示例只在本机更新，不会报名、下单或订票。

安装到设备前，在 DevEco Studio 中选择本机签名材料。仓库构建配置不含签名；`build-profile.local.json5` 被 Git 忽略，也不会自动合并到项目配置。

## 在页面中使用

先[配置本地 HAR](#使用本地-har)或添加源码依赖。在 `@Entry` 页面的 `build()` 中使用 `Column` 作为根容器，将 `ChatView` 放在其中。

```ts
import { ChatController, MockTransport } from '@arkgenie/core';
import { ChatView } from '@arkgenie/chat-ui';

@Entry
@ComponentV2
struct Index {
  private controller: ChatController = new ChatController(new MockTransport());

  build() {
    Column() {
      ChatView({
        controller: this.controller,
        enableCards: true,
        suggestedPrompts: ['如何接入模型服务？']
      })
        .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }
}
```

示例应用还打开了 `enableCards`，并用 `onCardAction` 接收按钮和表单事件。接入时先查看 [卡片消息格式](./a2ui.md) 和 [增强 Markdown](./api.md#增强-markdown)。默认 `ChatView` 只使用原生 Markdown。

## 使用本地 HAR

发行压缩包中，`libs/` 包含四个 Release HAR。`examples/native/` 与 `examples/enhanced/` 各有两份配置片段，分别合入宿主根目录和 `entry/` 的 `oh-package.json5`。保留现有工程的名称、版本和其他依赖。

将 `core.har`、`genui.har` 和 `chat_ui.har` 放到宿主工程的 `libs/`。需要增强 Markdown 时再加入 `rich_markdown.har`。本地构建的包保留了模块间的源码相对路径，需要在宿主根目录的 `oh-package.json5` 中用 `overrides` 指向对应 HAR。

```json5
{
  "dependencies": {
    "@arkgenie/core": "file:./libs/core.har",
    "@arkgenie/genui": "file:./libs/genui.har",
    "@arkgenie/chat-ui": "file:./libs/chat_ui.har",
    "@arkgenie/rich-markdown": "file:./libs/rich_markdown.har"
  },
  "overrides": {
    "@arkgenie/core": "file:./libs/core.har",
    "@arkgenie/genui": "file:./libs/genui.har",
    "@arkgenie/chat-ui": "file:./libs/chat_ui.har"
  }
}
```

在 `entry/oh-package.json5` 的 `dependencies` 中使用同一组包，路径前缀改为 `file:../libs/`。仅用原生 Markdown 时，从两处 `dependencies` 删除 `@arkgenie/rich-markdown`，从根目录 `overrides` 删除 `@arkgenie/chat-ui`。在宿主根目录运行 `ohpm install` 后构建。

## 连接模型服务

将 `MockTransport` 替换为 `OpenAiCompatibleProvider`，提供服务地址、凭据和模型名。宿主模块需要声明 `ohos.permission.INTERNET`。

```ts
import { ChatController, OpenAiCompatibleProvider } from '@arkgenie/core';

const controller = new ChatController(new OpenAiCompatibleProvider({
  baseUrl: 'https://api.example.com/v1/chat/completions',
  apiKey: 'YOUR_API_KEY',
  model: 'your-model'
}));
```

接口使用 OpenAI Chat Completions 风格的 SSE 数据。服务端需支持 `stream: true`；断线重试和工具调用行为见 [API 概览](./api.md)。

会话默认保存在内存中。需要重启恢复时，接入 [Preferences 存储](./storage.md)。
