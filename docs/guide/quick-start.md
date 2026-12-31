# 快速开始

## 运行示例

在 DevEco Studio 6.x 中打开仓库根目录并同步依赖。工程使用 SDK 26，最低兼容版本为 `6.0.0(20)`，具体配置见根目录 `build-profile.json5`。

选择 `entry` 模块运行，也可以在模拟器安装 [1.4.0 示例应用](https://github.com/GeorgeGcs/ArkGenie/releases/download/v1.4.0/ArkGenie-1.4.0-Demo-unsigned.hap)。示例默认用 `MockTransport` 将本地回复分片发送，无需 API Key。从首页可以直接打开以下示例。

| 点选 | 可验证的行为 |
| --- | --- |
| 周末骑行计划 | 调到每小时 13 公里，取消休息，预计到达时间变为 11:00。切换分段、累计、占比和列表后核对行程 |
| 混合排版 | 查看 Markdown 表格、任务列表和公式，点标题栏切换「增强」与「原生」 |
| 代码块 | 对比语法高亮和原生代码块，展开、收起并复制完整代码 |
| 来源问答 | 在正文中点编号，查看两条本地路书来源，然后勾选下方清单 |
| 短片和播客 | 打开弹窗播放静音短片，关闭后播放语音导览，试试暂停、拖动进度和重播 |
| 放映设置 | 调整音量、亮度和嵌套卡片中的对比度，核对底部数值，点「应用设置」 |
| 表单校验 | 用测试数据输入手机号和邮编，查看错误提示、修正后勾选确认并提交 |
| 活动报名 | 直接提交先显示昵称提示，再输入昵称、选场次、勾选说明并确认，卡片显示本次选择 |
| 路线对比 | 切换页签、组合偏好并查看推荐 |
| 集合时间 | 在系统弹窗里选择集合日期与时间，在卡片内调整返程时间，对照底部摘要 |
| 徒步清单 | 每勾选一项，已装好的件数随之变化 |
| 高铁车次 | 切换到 10:05，点「核对行程」。勾选「模拟首次提交失败」后确认，再点「重新提交」查看确认结果 |
| 双卡片 | 先勾选装备，再切换车次，两张卡片各自保留操作结果 |

点左上角返回或使用系统返回手势回到首页。正在生成的回复会停止。点首页右上角的历史图标，可按最近更新时间查找对话。应用重启后保留已保存的消息，卡片从消息原文恢复。

示例 JSON 放在 `entry/src/main/resources/rawfile/cards/`。`basic.json` 和 `basic-modal.json` 使用 Basic v0.9 目录。`journey.json` 需要注册 [`FareBadge`](./a2ui.md#自定义叶组件)。`DemoReplies.ets` 按提问选择回复，并在用户操作后更新当前卡片。示例只在本机更新，不会报名、下单或订票。

### 对照 Markdown 排版

点首页「排版调试」。先用「混排」对照同一篇骑行指南里的公式、脚注和表格。点「目录」跳到指定章节，点「返回原处」继续阅读。还可选择宽表、引用与脚注、公式、长代码或 10、50、100 KiB 长文。点「原文」可编辑样本，点「预览」查看结果。两种渲染器共用同一份文本，支持切换深色和大字。点「流式回放」后可以暂停、单步、调速或直接看全文。

在原生模式中，「复制表格」保留 Markdown，「复制到表格」输出可粘贴到电子表格的 TSV。代码块可切换换行与横滑，折叠时也能复制完整源码。正文中的「选择文字」用于增强模式的跨段复制。详见 [Markdown 接入](./api.md#增强-markdown)。

### 调试自己的卡片

点首页「卡片调试」，横滑模板栏，选择「邀请函 1.0」可编辑 [Basic 1.0 消息](./a2ui.md#选定协议版本)。改称呼、换时间，检查预览和提交事件。原有模板按 v0.9 解析，包括「预约参观」「表单校验」「短片」「播客」「网格」「高铁车次」和「活动报名」。点「编辑源码」粘贴单张卡片的 JSON 或 JSONL，无需 Markdown 围栏。点「应用并预览」后可以操作组件，查看最近 20 条事件的名称和组件 ID。

每个模板单独保留草稿、交互记录和上次有效预览。源码有误时可以点「上次预览」继续操作，也可以点「恢复示例」再应用。离开调试页会清除这些临时内容。页面不会把源码或事件发送到服务器。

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

### 运行发行包中的完整示例

若要在空白 Stage 工程复现首页与图表，使用 `examples/demo/` 的两份配置，复制四个 HAR、`entry/src/main/ets/`、`entry/src/main/resources/rawfile/` 和 `entry/src/main/resources/base/media/lake_ride.svg`。保留宿主的 `AppScope` 和 `module.json5`，入口指向 `pages/Index`。示例通过 `@ohos/mpchart` 3.0.31 绘图，原生、增强两套接入配置均不需要它。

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
