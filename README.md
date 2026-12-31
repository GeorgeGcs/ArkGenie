# ArkGenie

ArkGenie 是 HarmonyOS 原生对话组件库。一条流式回复里可以读 Markdown、查看公式和表格，也可以拖动滑块、切换图表，在原处确认结果。

**[下载 1.4.0](#下载发行包)** · [接入应用](#接入应用) · [Markdown 渲染](docs/guide/api.md#增强-markdown) · [A2UI 1.0](docs/guide/a2ui.md#选定协议版本) · [卡片调试](#卡片调试) · [运行示例](#运行示例)

| 混合排版 · [跳到第 47 天](docs/images/markdown-jump.jpeg) | 骑行图表 · [调整时速后](docs/images/ride-line.jpeg) | 邀请函 · [编辑卡片](#卡片调试) |
| :---: | :---: | :---: |
| [![沿湖骑行指南里的公式、引用和补给表格](docs/images/markdown-mixed.jpeg)](docs/images/markdown-mixed.jpeg) | [![周末骑行计划里的时速、休息选项和分段柱状图](docs/images/ride-overview.jpeg)](docs/images/ride-overview.jpeg) | [![卡片调试中的邀请函和可编辑的预览](docs/images/invite.jpeg)](docs/images/invite.jpeg) |

截图来自 HarmonyOS 6.0.2（API 22）手机模拟器。横屏截图使用接入同一组 HAR 的示例应用。在模拟器上安装[示例应用](https://github.com/GeorgeGcs/ArkGenie/releases/download/v1.4.0/ArkGenie-1.4.0-Demo-unsigned.hap)即可离线体验，真机安装前需要签名。[浏览示例首页](docs/images/gallery.jpeg) · [从源码运行](#运行示例)

## Markdown

打开首页的「排版调试」，用「混排」试读《沿湖骑行指南》。点「返程交通」跳到对应章节，点「返回原处」继续读。打开[目录](docs/images/markdown-outline.jpeg)，试试在 100 KiB 长文中[跳到指定章节](docs/images/markdown-jump.jpeg)。一段文字里有脚注，后面的公式仍能用增强排版。

换到「宽表」编辑原文，点「流式回放」就能看到一张表格逐行生成。可以暂停或单步查看。「复制表格」保留 Markdown 源码，「复制到表格」输出制表符分隔的文本，适合粘贴到电子表格。点「放大查看」后可左右滑动，横屏时能[同时查看五列数据](docs/images/markdown-wide.jpeg)。试试 10、50、100 KiB 长文，切换原生、增强、深色和大字，对照同一份内容。

| 宽表放大 | 引用与脚注 | 深色公式 |
| :---: | :---: | :---: |
| [![表格弹层保留表头、单元格和对齐方式](docs/images/markdown-expand.jpeg)](docs/images/markdown-expand.jpeg) | [![嵌套列表、引用式链接和文内注释](docs/images/markdown-notes.jpeg)](docs/images/markdown-notes.jpeg) | [![深色模式下的公式与代码高亮](docs/images/markdown-dark.jpeg)](docs/images/markdown-dark.jpeg) |

- 「来源问答」中，点正文编号可查看宿主传入的路书。`[ref_1]` 对应第一条来源，脚注 `[^note]` 则指向本条消息中的注释。[来源与图片设置](docs/guide/api.md#来源与脚注)
- 打开「混合排版」或「代码块」，点标题栏切换模式。原生支持段内选取和长代码折叠。增强模式使用 [lv-markdown-in 3.4.8](https://gitcode.com/weixin_44640245/lv-markdown-in) 显示公式、语法高亮和[跨段选区](docs/images/markdown-selection.jpeg)。长代码可换行或横滑，支持全屏查看。复制时保留源码中的换行和缩进。

[查看增强排版](docs/images/markdown-rich.jpeg) · [来源问答](docs/images/markdown-sources.jpeg) · [复制宽表](docs/images/markdown-table.jpeg)

| 原生排版 | 长代码折叠 | 语法高亮 |
| :---: | :---: | :---: |
| [![原生 Markdown 的表格、任务和代码块](docs/images/markdown-native.jpeg)](docs/images/markdown-native.jpeg) | [![原生代码块提供复制与展开按钮](docs/images/code-block.jpeg)](docs/images/code-block.jpeg) | [![增强模式高亮 TypeScript 示例](docs/images/code-rich.jpeg)](docs/images/code-rich.jpeg) |

## 动态生成 UI

### 周末骑行计划

打开首页的「周末骑行计划」，拖动滑块，把平均时速从 12 调到 13 km/h，预计到达时间从 11:40 提前到 11:30。取消两次休息后，预计 11:00 到达。点「核对行程」，在[确认窗口](docs/images/ride-review.jpeg)查看时间和休息安排。点正文里的「路段明细」可跳到文末的补给表，返回后保留刚才的选择。

| 累计骑行时间 | 分段占比 | Basic 列表 |
| :---: | :---: | :---: |
| [![折线图显示各段累计骑行用时](docs/images/ride-line.jpeg)](docs/images/ride-line.jpeg) | [![环形图展示四段骑行时间的占比](docs/images/ride-donut.jpeg)](docs/images/ride-donut.jpeg) | [![同一份数据按路段列出里程、用时和到达时间](docs/images/ride-list.jpeg)](docs/images/ride-list.jpeg) |

示例把 [A2UI 1.0 消息](entry/src/main/ets/config/RideMessage.ets)和 Markdown 放在同一条回复中。图表由示例应用注册的 [ArkUI 组件](entry/src/main/ets/pages/RideChart.ets)绘制，支持[窄屏和深色显示](docs/images/ride-dark.jpeg)。点「切到列表」可以查看仅用 Basic 组件的版本。接入库时无需安装 MPChart。

对话默认使用 v0.9。将 `new ComponentCatalog('1.0')` 传给 `ChatView.cardCatalog` 并打开 `enableCards`，即可接收 1.0 消息。版本之间的数据更新和删除规则不同，详见[接入示例](docs/guide/a2ui.md#选定协议版本)和[适配范围](docs/guide/a2ui.md#适配范围)。

### 表单和媒体

| 播客 | 放映设置 | 表单校验 |
| :---: | :---: | :---: |
| [![语音导览的播放时间和暂停按钮](docs/images/podcast.jpeg)](docs/images/podcast.jpeg) | [![网格内的滑块控制音量、亮度和对比度](docs/images/native-grid.jpeg)](docs/images/native-grid.jpeg) | [![手机号和邮政编码格式校验](docs/images/advanced-form.jpeg)](docs/images/advanced-form.jpeg) |

- 「短片和播客」展示两张媒体卡片。点开[短片](entry/src/main/resources/rawfile/cards/movie.json)播放 [16 秒静音视频](docs/images/movie.jpeg)，关闭后可以收听[语音导览](entry/src/main/resources/rawfile/cards/podcast.json)。示例把指定地址映射到包内素材，在线播放需由[宿主授权](docs/guide/a2ui.md#音视频播放)。
- 「放映设置」展示[自定义网格](entry/src/main/resources/rawfile/cards/native-grid.json)。滑块和底部数值双向联动，点「应用设置」只回传音量和亮度。卡片可用宽度足够时会显示[两列布局](docs/images/grid-wide.jpeg)。
- 「表单校验」用[手机号和邮编](entry/src/main/resources/rawfile/cards/advanced-form.json)演示 `regex`。修改错误后再勾选确认，按钮会重新检查提交条件。

### 行程确认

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

同一条回复可以有[多张独立的卡片](docs/images/chat-cards.jpeg)。查看[本地 SSE 双卡片](docs/images/sse-cards.jpeg)或[车次选择结果](docs/images/train.jpeg)。

## 卡片调试

点首页「生成式 UI」右侧的「卡片调试」。可以先选[邀请函 1.0](entry/src/main/resources/rawfile/cards/invite.json)，修改称呼和时间，观察预览跟着更新。横滑切换八个模板，点「编辑源码」修改 JSON 或 JSONL，再点「应用并预览」。可以直接操作卡片，查看最近 20 条事件的名称和组件 ID。源码有误时可回到上次有效预览。

| 编辑源码 | 操作卡片 | 查看提交事件 |
| :---: | :---: | :---: |
| [![编辑预约卡片的 A2UI 源码](docs/images/playground-source.jpeg)](docs/images/playground-source.jpeg) | [![选中下午并查看交互事件](docs/images/playground-events.jpeg)](docs/images/playground-events.jpeg) | [![车次变更和确认事件](docs/images/playground-journey.jpeg)](docs/images/playground-journey.jpeg) |

## 下载发行包

**ArkGenie 1.4.0** · [GitHub Release](https://github.com/GeorgeGcs/ArkGenie/releases/tag/v1.4.0) · [GitCode 发行版列表](https://gitcode.com/GeorgeGcs/ArkGenie/releases)

1.4.0 更新了代码和表格操作，新增长文目录、A2UI 1.0 消息子集与骑行图表示例。[更新记录](CHANGELOG.md) · [1.3.0](https://github.com/GeorgeGcs/ArkGenie/releases/tag/v1.3.0) · [1.2.0](https://github.com/GeorgeGcs/ArkGenie/releases/tag/v1.2.0) · [1.1.1](https://github.com/GeorgeGcs/ArkGenie/releases/tag/v1.1.1)

| 文件 | 用途 | 下载 |
| --- | --- | --- |
| `ArkGenie-1.4.0-HAR.zip` | 四个 HAR、三组接入配置、示例源码和离线媒体 | [GitHub](https://github.com/GeorgeGcs/ArkGenie/releases/download/v1.4.0/ArkGenie-1.4.0-HAR.zip) |
| `ArkGenie-1.4.0-Demo-unsigned.hap` | 离线体验示例，模拟器可安装，真机需签名 | [GitHub](https://github.com/GeorgeGcs/ArkGenie/releases/download/v1.4.0/ArkGenie-1.4.0-Demo-unsigned.hap) |
| `SHA256SUMS` | 核对 ZIP 和 HAP 的 SHA-256 | [GitHub](https://github.com/GeorgeGcs/ArkGenie/releases/download/v1.4.0/SHA256SUMS) |

接入已有工程请下载 `ArkGenie-1.4.0-HAR.zip`，按下方[接入步骤](#接入应用)配置。平台自动生成的源码压缩包不含编译好的 HAR。

从 **1.3.0** 升级时，已有卡片仍按 v0.9 解析。使用自定义增强渲染器的应用，请把 `context.slot` 和 `context.references` 一起传给 `RichMarkdown`。如果按类型处理 `onMarkdownCopy` 回调，还需处理新增的 `tsv` 类型。[查看完整接入代码](docs/guide/api.md#增强-markdown)

## 组件模块

| 模块 | 用途 |
| --- | --- |
| `@arkgenie/core` | 消息状态、SSE 传输、OpenAI 兼容接口、会话存储和事件订阅 |
| `@arkgenie/chat-ui` | 消息列表、输入框、原生 Markdown、对话卡片和主题 |
| `@arkgenie/genui` | A2UI v0.9、v0.9.1 和 1.0 消息子集、本地 `op` 操作、数据绑定和 ArkUI 渲染 |
| `@arkgenie/rich-markdown` | 可选的 `lv-markdown-in` 适配器，提供公式、代码高亮和长文懒加载 |
| `entry` | 示例应用，默认使用本地演示数据 |

## 环境

- DevEco Studio 6.x，工程 `modelVersion` 为 `26.0.0`。
- 工程配置为 `compatibleSdkVersion: 6.0.0(20)` 和 `targetSdkVersion: 26.0.0`。
- 主机测试使用 Node.js 22+。

## 运行示例

在 DevEco Studio 中打开仓库根目录，同步依赖后运行 `entry` 模块。默认使用本地回复，无需网络或 API Key。

首页提供「周末骑行计划」「混合排版」「代码块」「来源问答」等示例。可以直接点选，也可以在输入框提问。试试「活动报名」的校验、「路线对比」的多选推荐，或在「双卡片」中先勾选装备，再选择高铁车次。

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
| 运行完整示例（含骑行图表） | 四个 HAR 和包内 `entry/src/main/`，示例依赖 `@ohos/mpchart` | `examples/demo/` |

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
- 原生 Markdown 支持标题、嵌套引用与列表、任务项、表格、组合强调、删除线、链接和脚注。`onLink` 将链接交给宿主。`allowMarkdownImage`、`allowCardImage` 和 `allowMedia` 分别控制正文图片、卡片图片和媒体，默认拒绝。局部复制成功后通过 `onMarkdownCopy` 通知宿主。
- 默认会话存储为内存。`PreferencesSessionStore` 提供本地持久化，宿主也可实现 `SessionStore`。
- 语音、附件、引用和反馈提供 UI 事件接口。录音、文件选择、上传及业务处理由宿主接入。
- `enableCards` 默认关闭。打开后，助手回复可以混排 Markdown 和多个 `a2ui` 代码块。每个代码块独立维护组件和数据，解析失败时显示原文。参见 [生成式 UI](docs/guide/a2ui.md)。
- 默认目录包含 A2UI v0.9 的 18 个 Basic 组件名和 `Markdown`、`Table`。可[注册自定义叶组件](docs/guide/a2ui.md#自定义叶组件)或[启用网格与滑块](docs/guide/a2ui.md#可交互网格)。`A2uiClient` 生成模型指令并编码按钮事件，`onCardAction` 将动作交给宿主，库不会自动发起业务请求。
- 在[固定版本的上游样例](https://github.com/a2ui-project/a2ui/tree/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/catalogs/basic/v0_9/examples)中，43 份可用默认目录解析。注册两项网格扩展后可解析全部 44 份。1.0 的 [43 份 Basic 示例](https://github.com/a2ui-project/a2ui/tree/93730e57acf2d653f9b572da1d2ed094840c03d7/catalogs/basic/v1/examples)可用[回放脚本](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/tests/verify-basic-v1.cjs)检查消息、组件和事件。支持的字段、绑定和交互范围见[组件目录](docs/guide/a2ui.md#组件与数据)。

## 构建发行包

在已配置 DevEco 命令行工具和 Python 3.10+ 的环境中，从仓库根目录执行以下命令。Windows 下可用 `hvigorw.bat` 和 `python`。

```sh
ohpm install
hvigorw --mode module -p product=default -p module=core@default,genui@default,chat_ui@default,rich_markdown@default -p buildMode=release assembleHar --no-daemon
hvigorw --mode module -p product=default -p module=entry@default -p buildMode=release assembleHap --no-daemon
python scripts/package-release.py --output build/release
```

脚本检查模块名、版本、Release 标记和许可证，输出 HAR 压缩包、未签名 Demo HAP 和 `SHA256SUMS`。压缩包包含原生、增强和完整示例三组[宿主配置](docs/guide/quick-start.md#使用本地-har)。仅使用原生 Markdown 时，宿主无需安装公式和高亮依赖。真机发行需要自行签名。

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

主机测试使用平台 API 替身。[可选脚本](tests/README.md)可验证 AGenUI、A2UI 官方样例和正则分析器。模拟器验证覆盖本页示例，真机兼容性需在目标设备上另行验证。

文档站源码位于 `docs/`，在该目录安装依赖后运行 `npm run docs:dev`。

## License

[Apache-2.0](LICENSE)

第三方代码的来源与许可证见 [Third-party notices](THIRD_PARTY_NOTICES.md)。
