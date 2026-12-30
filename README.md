# ArkGenie

HarmonyOS 原生对话组件库。一条流式回复可以同时展示 Markdown、数学公式和可交互的 ArkUI 卡片。

**[下载 1.2.0](#下载发行包)** · [接入应用](#接入应用) · [Markdown 渲染](docs/guide/api.md#增强-markdown) · [动态卡片协议](docs/guide/a2ui.md) · [卡片调试](#卡片调试) · [运行示例](#运行示例)

| 示例首页 | Markdown | 生成式 UI |
| :---: | :---: | :---: |
| [![首页按 Markdown 和生成式 UI 展示八个示例](docs/images/gallery.jpeg)](docs/images/gallery.jpeg) | [![表格、任务项、数学公式和 TypeScript 语法高亮](docs/images/markdown-rich.jpeg)](docs/images/markdown-rich.jpeg) | [![在一条回复中勾选徒步装备和切换车次](docs/images/chat-cards.jpeg)](docs/images/chat-cards.jpeg) |

截图来自 HarmonyOS 6.0.2（API 22）手机模拟器。[下载示例应用](https://github.com/GeorgeGcs/ArkGenie/releases/download/v1.2.0/ArkGenie-1.2.0-Demo-unsigned.hap)即可离线体验 8 个示例和卡片调试页，也可以[从源码运行](#运行示例)。

## Markdown

打开「混合排版」，点标题栏的「原生」或「增强」即可对比同一条消息。原生模式支持表格对齐、只读任务和代码复制。增强模式用 [lv-markdown-in](https://gitcode.com/weixin_44640245/lv-markdown-in) 渲染公式和语法高亮。

| 原生排版 | 长代码折叠 | 语法高亮 |
| :---: | :---: | :---: |
| [![原生 Markdown 的表格、任务和代码块](docs/images/markdown-native.jpeg)](docs/images/markdown-native.jpeg) | [![原生代码块提供复制与展开按钮](docs/images/code-block.jpeg)](docs/images/code-block.jpeg) | [![增强模式高亮 TypeScript 示例](docs/images/code-rich.jpeg)](docs/images/code-rich.jpeg) |

## 动态生成 UI

在「高铁车次」中点「换一班」，从 08:10 换到 10:05。打开「核对行程」，勾选「模拟首次提交失败」再确认。重新提交成功后，弹窗关闭，出发时间写回原卡片。示例使用本地数据，不会订票。

| 核对行程 | 超时后重试 | 确认结果 |
| :---: | :---: | :---: |
| [![弹窗显示 10:05 出发的高铁和二等座票价](docs/images/journey-modal.jpeg)](docs/images/journey-modal.jpeg) | [![模拟超时后保留车次并显示重新提交](docs/images/journey-retry.jpeg)](docs/images/journey-retry.jpeg) | [![确认后回到原卡片，显示已选出发时间](docs/images/journey-success.jpeg)](docs/images/journey-success.jpeg) |

[基础弹窗](entry/src/main/resources/rawfile/cards/basic-modal.json)只用 A2UI Basic 组件。[车次卡片](entry/src/main/resources/rawfile/cards/journey.json)的座席和票价由宿主注册的 [`FareBadge`](entry/src/main/ets/pages/DemoCatalog.ets) 渲染。提交时，宿主决定发往哪个服务以及回写哪些字段。参见[确认与异步提交](docs/guide/a2ui.md#确认与异步提交)。

[活动报名](entry/src/main/resources/rawfile/cards/signup.json)展示表单校验。空表单会提示填写昵称。选好场次、勾选说明后，宿主收到按钮事件，在原卡片里显示报名结果。

| 提交前校验 | 选择后回写 | 时间选择 |
| :---: | :---: | :---: |
| [![提交时提示昵称长度，报名尚未确认](docs/images/signup-validation.jpeg)](docs/images/signup-validation.jpeg) | [![输入昵称 Lin、选择下午场并确认报名](docs/images/signup-success.jpeg)](docs/images/signup-success.jpeg) | [![骑行卡片中用原生选择器调整返程时间](docs/images/schedule-time.jpeg)](docs/images/schedule-time.jpeg) |

还可以在卡片中组合页签、表格、多选和可重复的列表项。点开[系统日期弹窗](docs/images/schedule-date.jpeg)或查看[日期时间更新结果](docs/images/schedule-result.jpeg)。

| 路线对比 | 偏好推荐 | 清单回写 |
| :---: | :---: | :---: |
| [![路线对比页签，表格展示两条路线的里程](docs/images/route-compare.jpeg)](docs/images/route-compare.jpeg) | [![切换到出发提醒，勾选看湖、登高、拍照并获得推荐](docs/images/route-result.jpeg)](docs/images/route-result.jpeg) | [![徒步清单的三项装备全部勾选，检查结果已更新](docs/images/packing.jpeg)](docs/images/packing.jpeg) |

同一条回复可以有多张独立的卡片。查看[本地 SSE 双卡片](docs/images/sse-cards.jpeg)或[车次选择结果](docs/images/train.jpeg)。

## 卡片调试

点首页「生成式 UI」右侧的「卡片调试」。选择模板，点「编辑源码」修改 JSON 或 JSONL，再点「应用并预览」。可以直接操作卡片，查看最近 20 条事件的名称和组件 ID。源码有误时可回到上次有效预览。

| 编辑源码 | 操作卡片 | 查看提交事件 |
| :---: | :---: | :---: |
| [![编辑预约卡片的 A2UI 源码](docs/images/playground-source.jpeg)](docs/images/playground-source.jpeg) | [![选中下午并查看交互事件](docs/images/playground-events.jpeg)](docs/images/playground-events.jpeg) | [![车次变更和确认事件](docs/images/playground-journey.jpeg)](docs/images/playground-journey.jpeg) |

## 下载发行包

**ArkGenie 1.2.0** · [GitHub Release](https://github.com/GeorgeGcs/ArkGenie/releases/tag/v1.2.0)

1.2.0 新增弹窗、异步提交、自定义叶组件和卡片调试页。继续使用 1.1 系列时，可下载 [1.1.1 修复版](https://github.com/GeorgeGcs/ArkGenie/releases/tag/v1.1.1)，包含会话、表单和流式代码块修复。详见[更新记录](CHANGELOG.md)。

| 文件 | 用途 | 下载 |
| --- | --- | --- |
| `ArkGenie-1.2.0-HAR.zip` | 四个编译好的 HAR、两套接入配置和示例数据 | [GitHub](https://github.com/GeorgeGcs/ArkGenie/releases/download/v1.2.0/ArkGenie-1.2.0-HAR.zip) |
| `ArkGenie-1.2.0-Demo-unsigned.hap` | 离线体验示例，模拟器可安装，真机需签名 | [GitHub](https://github.com/GeorgeGcs/ArkGenie/releases/download/v1.2.0/ArkGenie-1.2.0-Demo-unsigned.hap) |
| `SHA256SUMS` | 核对 ZIP 和 HAP 的 SHA-256 | [GitHub](https://github.com/GeorgeGcs/ArkGenie/releases/download/v1.2.0/SHA256SUMS) |

接入已有工程请下载 `ArkGenie-1.2.0-HAR.zip`，按下方[接入步骤](#接入应用)配置。平台自动生成的源码压缩包不含编译好的 HAR。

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
- 工程配置为 `compatibleSdkVersion: 6.0.0(20)` 和 `targetSdkVersion: 26.0.0`。
- 主机测试使用 Node.js 22+。

## 运行示例

在 DevEco Studio 中打开仓库根目录，同步依赖后运行 `entry` 模块。默认使用本地回复，无需网络或 API Key。

首页上方是「混合排版」和「代码块」，下方有 6 个生成式 UI 示例。可以直接点选，也可以在输入框提问。试试「活动报名」的校验、「路线对比」的多选推荐，或在「双卡片」中先勾选装备，再选择高铁车次。

点返回箭头可回到首页，从右上角的历史记录继续对话。当前页面内切换会话会保留卡片操作。重启应用后，历史消息仍可见，卡片从消息原文重新加载。详见[快速开始](docs/guide/quick-start.md)。

另见 [AGenUI 航班样例实拍](docs/images/flight.jpeg)。[原始数据](https://github.com/AGenUI/AGenUI/tree/66333730bdd934694caa99bc3c42fa0796438bf7/samples/protocols/flight-schedule)通过本地 SSE 接口送入，仅供演示。

真机安装前，需在 DevEco Studio 中配置本机签名。仓库的 `build-profile.json5` 不含签名材料，`build-profile.local.json5` 已被 Git 忽略。本地文件不会自动合并到构建配置中。

## 接入应用

### 使用本地 HAR

解压[发行包](#下载发行包)，从 `libs/` 中选取所需文件，复制到宿主工程根目录的 `libs/`。

| 功能 | 需要的文件 | 包内配置目录 |
| --- | --- | --- |
| 原生 Markdown、流式对话和动态卡片 | `core.har`、`genui.har`、`chat_ui.har` | `examples/native/` |
| 另加公式和语法高亮 | 上述三个文件及 `rich_markdown.har` | `examples/enhanced/` |

1. 将所选配置目录中 `oh-package.json5` 的 `dependencies` 和 `overrides` 合入宿主根目录的同名文件。保留 `overrides`，让模块间的依赖指向本地 HAR。
2. 将该目录中 `entry/oh-package.json5` 的 `dependencies` 合入宿主的 `entry/oh-package.json5`。根目录使用 `file:./libs/`，`entry` 使用 `file:../libs/`。保留宿主原有的包名、版本和其他依赖。
3. 在宿主根目录执行 `ohpm install`，再在 DevEco Studio 中同步工程。完整配置见[本地 HAR 接入示例](docs/guide/quick-start.md#使用本地-har)。

### 使用源码

如果直接依赖仓库源码，将以下依赖合入宿主模块的 `oh-package.json5`，路径按模块位置调整。每个模块只选一种接入方式。

```json5
{
  "dependencies": {
    "@arkgenie/core": "file:../core",
    "@arkgenie/chat-ui": "file:../chat-ui",
    "@arkgenie/genui": "file:../genui"
  }
}
```

### 添加对话页面

将下面的代码放到 `entry/src/main/ets/pages/Index.ets`。运行后点击建议问题即可看到本地流式回复，无需 API Key。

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
        showMessageActions: false,
        showFeedback: false,
        suggestedPrompts: ['如何接入模型服务？']
      })
        .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }
}
```

默认使用原生 Markdown。选择增强配置后，按[增强 Markdown 示例](docs/guide/api.md#增强-markdown)定义 `rich`，在 `ChatView` 中设置 `markdownBuilder: rich`。`enableCards: true` 允许在回复中渲染 [`a2ui` 卡片](docs/guide/a2ui.md#在对话中显示卡片)。

要使用示例应用的宽版排版，从 `@arkgenie/chat-ui` 导入 `ChatTheme`，在 `ChatView` 中设置 `theme: ChatTheme.reading()`。可通过 `emptyBuilder` 自定义没有消息时的首页。

需要复制或点赞时，移除上面对应的 `false` 开关，按[消息操作示例](docs/guide/api.md#对话卡片)接入回调。没有处理函数的操作会自动隐藏。

### 连接模型服务

使用 OpenAI Chat Completions 兼容服务时，可以这样创建传输实例。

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
- 上下文默认保留最近 20 轮，历史正文预算为 32000 字符。最新一轮和 system prompt 始终保留。可通过 `setContextPolicy()` 调整。
- SSE 已收到正文或工具调用后不再自动重连，避免重复生成。工具参数分片聚合后以 `done` 事件通知宿主，工具执行由宿主处理。
- SSE 解析器移植自 `eventsource-parser`，支持多行事件、CR/LF/CRLF 分片和事件元数据。默认按空行结束事件，旧网关可配置 `eventMode: 'line'`。
- 消息列表使用 `Repeat.virtualScroll()`。用户向上滚动时暂停跟随，到达底部后恢复。
- 原生 Markdown 支持标题、引用、列表、只读任务项、表格、删除线和链接。流式预览会临时补齐行内样式。长代码可折叠、横向滚动和一键复制。`onLink` 将网址交给宿主。公式和代码高亮可通过 [增强渲染器](docs/guide/api.md#增强-markdown) 接入。
- 默认会话存储为内存。`PreferencesSessionStore` 提供本地持久化，宿主也可实现 `SessionStore`。
- 语音、附件、引用和反馈提供 UI 事件接口。录音、文件选择、上传及业务处理由宿主接入。
- `enableCards` 默认关闭。打开后，助手回复可以混排 Markdown 和多个 `a2ui` 代码块。每个代码块独立维护组件和数据，解析失败时显示原文。参见 [生成式 UI](docs/guide/a2ui.md)。
- 卡片内置 18 种组件，包含 v0.9 Basic 子集和扩展。应用可[注册自定义叶组件](docs/guide/a2ui.md#自定义叶组件)。`A2uiClient` 可以生成模型指令并编码按钮事件。`onCardAction` 将动作交给宿主，库不执行远端脚本，也不会自动发起业务请求。

## 构建发行包

在已配置 DevEco 命令行工具和 Python 3.10+ 的环境中，从仓库根目录执行以下命令。Windows 下可用 `hvigorw.bat` 和 `python`。

```sh
ohpm install
hvigorw --mode module -p product=default -p module=core@default,genui@default,chat_ui@default,rich_markdown@default -p buildMode=release assembleHar --no-daemon
hvigorw --mode module -p product=default -p module=entry@default -p buildMode=release assembleHap --no-daemon
python scripts/package-release.py --output build/release
```

脚本检查模块名、版本、Release 标记和许可证，输出 HAR 压缩包、未签名 Demo HAP 和 `SHA256SUMS`。压缩包包含原生、增强两套[宿主配置](docs/guide/quick-start.md#使用本地-har)。仅使用原生 Markdown 时，宿主无需安装公式和高亮依赖。真机发行需要自行签名。

## 文档与检查

- [快速开始](docs/guide/quick-start.md)
- [API 概览](docs/guide/api.md)
- [会话持久化](docs/guide/storage.md)
- [生成式 UI](docs/guide/a2ui.md)
- [测试说明](tests/README.md)

在仓库根目录运行主机检查。

```sh
npm install
npm test
npm run check:core
```

主机测试使用平台 API 替身。另有两个可选脚本分别检查 [AGenUI 和 A2UI 官方样例](tests/README.md)。模拟器验证覆盖本页示例，真机兼容性需在目标设备上另行验证。

文档站源码位于 `docs/`，在该目录安装依赖后运行 `npm run docs:dev`。

## License

[Apache-2.0](LICENSE)

第三方代码的来源与许可证见 [Third-party notices](THIRD_PARTY_NOTICES.md)。
