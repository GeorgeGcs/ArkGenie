# 快速开始

## 运行示例

在 DevEco Studio 6.x 中打开仓库根目录并同步依赖。工程使用 SDK 26，最低兼容版本为 `6.0.0(20)`，具体配置见根目录 `build-profile.json5`。

选择 `entry` 模块运行。示例默认使用 `MockTransport`，通过本地固定文本模拟流式回复，无需 API Key。

安装到设备前，在 DevEco Studio 中选择本机签名材料。仓库构建配置不含签名；`build-profile.local.json5` 被 Git 忽略，也不会自动合并到项目配置。

## 在页面中使用

宿主先添加 `@arkgenie/core` 和 `@arkgenie/chat-ui` 的本地源码或 HAR 依赖，见仓库 README。

```ts
import { ChatController, MockTransport } from '@arkgenie/core';
import { ChatView } from '@arkgenie/chat-ui';

@Entry
@ComponentV2
struct Index {
  private controller: ChatController = new ChatController(new MockTransport());

  build() {
    ChatView({ controller: this.controller })
  }
}
```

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
