# 消息格式与组件目录

`@arkgenie/genui` 把 JSON 消息渲染成 ArkUI 组件。可以在对话里显示卡片，也可以单独使用 `A2uiSurfaceView`。默认支持 v0.9 消息子集和原有的 `op` 格式。需要新版时，按[版本表](#选定协议版本)启用 Basic 1.0 或 v0.9.1。

[预约示例](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/resources/rawfile/cards/basic.json)和[行程确认](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/resources/rawfile/cards/basic-modal.json)使用 [Basic v0.9 目录](https://github.com/a2ui-project/a2ui/blob/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/catalogs/basic/v0_9/catalog.json)。`createSurface` 指定 `catalogId`，单选值使用数组，按钮通过 `child` 引用文字。其他示例用了 `styles` 等扩展。路线对比还用了 `Markdown` 和 `Table`，高铁车次使用宿主注册的 `FareBadge`。

HAR 压缩包保留了示例的目录结构。离线查看时，可在 `entry/src/main/resources/rawfile/cards/` 找到全部 JSON，在 `entry/src/main/ets/pages/DemoCatalog.ets` 查看票价组件、网格注册和本地媒体授权，在 `entry/src/main/ets/config/DemoReplies.ets` 查看提交回调。

在 [Basic v0.9 示例目录](https://github.com/a2ui-project/a2ui/tree/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/catalogs/basic/v0_9/examples)中，有 43 份只依赖标准组件，另有一份 `native-grid` 使用 `CustomGrid` 和 `CustomSlider`。默认目录包含 18 个 Basic 组件名和 `Markdown`、`Table` 两个扩展。下面列出支持的属性和交互范围，完整的协议校验仍由宿主负责。

## Basic 1.0

在卡片调试页选「邀请函 1.0」，修改称呼和见面时间，预览会同步更新。清空称呼后，确认按钮会禁用。[完整消息](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/resources/rawfile/cards/invite.json)同时展示了 `TextField`、`ChoicePicker`、`formatString` 和按钮校验。

### 选定协议版本

请为每个对话选择一套目录。同一份目录传给 `ChatView.cardCatalog` 和 `A2uiClient.instruction(events, catalog)`。严格模式要求先创建卡片，版本和注册目录不匹配时拒绝消息。根组件的 `id` 为 `root`。

| 构造方式 | 消息和绑定 | 根数据更新 | 删除数据 |
| --- | --- | --- | --- |
| `new ComponentCatalog()` | `v0.9` 与本地 `op`，保留原有样式与扩展 | v0.9 根对象递归合并 | 显式 `null` 是值 |
| `new ComponentCatalog('v0.9.1')` | `v0.9.1`，沿用 `path`、`call`、`checks` | 替换 | 省略 `value` 删除该路径，显式 `null` 是值 |
| `new ComponentCatalog('1.0')` | `1.0`，使用 `@path`、`@call`、`@checks` | 替换，也可在 `createSurface` 内同时给出 `components` 和 `dataModel` | `value: null` 删除该路径，省略值会报错 |

1.0 的版本号没有 `v` 前缀。v0.9.1 和 1.0 对同一 `surfaceId` 重复创建会报错，删除后可重建。删除数组项会将它置为 `null`，保留下标。仅传入有变化的组件即可更新预览，未改动的输入节点会复用。通过 `A2uiCardStream` 分片接收时，已到达的内容可以先显示。`end()` 校验成功前，控制器拒绝修改输入、打开弹窗、提交事件和同步数据模型。

以下是可以直接传给 1.0 目录的两条消息。把它们放进助手消息的 `a2ui` 围栏，或逐行交给 `A2uiCardStream.feed`。

```jsonl
{"version":"1.0","createSurface":{"surfaceId":"ride","components":[{"id":"root","component":"Column","children":["title","ready"]},{"id":"title","component":"Text","text":"## 周末骑行"},{"id":"ready","component":"CheckBox","label":"已检查车灯","value":{"@path":"/ready"}}]}}
{"version":"1.0","updateDataModel":{"surfaceId":"ride","path":"/","value":{"ready":false}}}
```

### 文字与列表

聊天组件会为 1.0 的 `Text` 与按钮标签解析简单 Markdown，包括标题、强调、删除线、行内代码和列表。动态路径和格式化函数先求值再排版。链接只显示标签，图片只显示说明，文字中的围栏不会执行另一张卡片。v0.9 需要显式设置 `catalog.formatText = true`。单独使用 `genui` 时保留原字符串，安装了 `chat-ui` 可按下例传入 `cardTextBuilder`。

```ts
import { A2uiRendererController, A2uiSurfaceView, ComponentCatalog } from '@arkgenie/genui';
import { cardTextBuilder } from '@arkgenie/chat-ui';

@Entry
@ComponentV2
struct RideCheck {
  private card: A2uiRendererController = new A2uiRendererController(new ComponentCatalog('1.0'));

  aboutToAppear(): void {
    const errors = this.card.applyJson('{"version":"1.0","createSurface":{"surfaceId":"ride",' +
      '"components":[{"id":"root","component":"Text","text":"## 周末骑行"}]}}');
    if (errors.length) { throw new Error(errors[0]); }
  }

  build() {
    Column() {
      A2uiSurfaceView({ controller: this.card, surfaceId: 'ride', textBuilder: cardTextBuilder })
    }.width('100%').height('100%')
  }
}
```

列表模板仍用 `"children":{"componentId":"row","path":"/items"}`。在行内，`{"@path":"name"}` 读取当前行，`{"@path":"/name"}` 读取根字段。事件的 `context` 允许嵌套对象与数组，`@@` 转义开头的 `@`。行序号用 `{"@call":"@index","args":{"offset":1}}` 取得，省略偏移量从 0 开始。

`ChoicePicker` 默认显示单选或多选标记。`displayStyle: "chips"` 改用标签按钮。`filterable: true` 启用本地筛选，搜索框按选项的显示文字匹配，筛选不会清空已选值。

### 校验和数据回传

- 1.0 的输入框和按钮各自使用 `@checks`。路径条件可以返回布尔值或 `{"valid":false,"message":"该时段已满"}`。按钮使用自身校验结果，输入框的校验提示只在操作后显示。
- `A2uiClient.actionMessage(action)` 编码按钮事件，保留版本、`context` 和 1.0 的 `userMessage`。`controller.setEventPolicy` 能进一步限定严格模式下允许的事件。请在发起业务请求前核对动作、来源组件和参数。不要将真实凭据放入生成式卡片。
- `sendDataModel: true` 只表示请求同步。宿主需要通过 `setModelPolicy` 为具体卡片授权，再主动调用 `modelMessage()` 取得快照。没有可同步的数据、仍有未补齐的节点、含密码框或任一请求未获批准时，返回 `undefined`。库不会自行发送快照。显式授权前请检查全部字段。
- 「周末骑行计划」通过 [RideChart.ets](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/ets/pages/RideChart.ets) 注册 `RideChart` 和 `RideSummary`。图表只使用四段内置路线的数据，点击「切到列表」切换至标准 Basic 组件。应用只在确认时处理时速、是否休息和到达时间三个字段。

### 适配范围

按 [Basic 1.0 示例](https://github.com/a2ui-project/a2ui/tree/93730e57acf2d653f9b572da1d2ed094840c03d7/catalogs/basic/v1/examples)核对 43 个场景。支持 18 种组件、四种卡片命令、已注册的叶组件与本地格式化和校验函数。协议覆盖由[回归脚本](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/tests/README.md)说明。

1.0 入口仅处理已注册的本地目录和 `action.event`。未实现远程加载目录、任意 `functionCall`、异步函数响应、SVG 路径图标和完整的样式与无障碍属性。宿主仍应按上游 Schema 检查消息。本文后面的 `styles`、`Markdown`、`Table` 和本地 `op` 示例请使用默认目录。

## 在对话中显示卡片

给 `ChatView` 设置 `enableCards: true`。让模型或服务端在助手回复中输出以下内容。每一行 JSON 都是完整的消息，网络分片可以落在任意字符之间。

````text
请确认随身物品。

```a2ui
{"version":"v0.9","createSurface":{"surfaceId":"bag"}}
{"version":"v0.9","updateComponents":{"surfaceId":"bag","components":[{"id":"root","component":"List","children":{"componentId":"item","path":"/items"}},{"id":"item","component":"CheckBox","label":{"path":"name"},"value":{"path":"packed"}}]}}
{"version":"v0.9","updateDataModel":{"surfaceId":"bag","path":"/","value":{"items":[{"name":"水壶","packed":true},{"name":"头灯","packed":false}]}}}
```

勾选后可以继续提问。
````

勾选「头灯」会把 `/items/1/packed` 改为 `true`，然后触发 `change`。宿主在 `onCardAction(messageId, action, controller)` 里可以读取该卡片的最新数据。每个围栏有自己的控制器，即使两张卡片的 `surfaceId` 相同也互不影响。

```ts
import { A2uiAction, A2uiActionType, A2uiOp, A2uiRendererController } from '@arkgenie/genui';

function handleAction(messageId: string, action: A2uiAction, card: A2uiRendererController): void {
  if (action.type !== A2uiActionType.PRESS || action.name !== 'train.pick') { return; }
  const time = action.context?.['time'];
  if (typeof time === 'string') {
    card.apply({ op: A2uiOp.UPDATE_DATA, surfaceId: action.surfaceId, path: '/status', value: '已选 ' + time })
  }
}
```

上述按钮处理对应示例工程的 `cards/train.json`。`event` 按钮发送 `press`，`functionCall` 按钮发送 `functionRequest`。事件含 `surfaceId`、`componentId`、`type`，还可带 `name`、`value`、列表项的 `scope` 和解析后的 `context`。参数在点击时取值。业务权限、参数校验和实际操作由宿主负责，组件不会执行模型提供的函数或脚本。

## A2UI v0.9 消息

一条消息包含 `"version": "v0.9"` 和下列一个字段。每个操作的参数都含 `surfaceId`。

| 字段 | 行为 |
| --- | --- |
| `createSurface` | 新建或重置卡片。可省略，先发组件或数据时自动创建 |
| `updateComponents` | 按 `id` 添加或替换 `components` 中的定义，只显示 `root` 及其后代。允许先引用后定义 |
| `updateDataModel` | `path` 省略、为空或为 `/` 时，递归合并根对象，数组整体替换。其他路径用 `value` 替换对应值 |
| `deleteSurface` | 删除卡片，保留前后的 Markdown |

### 组件与数据

| 组件 | 支持的用法 |
| --- | --- |
| `Row`、`Column`、`Card`、`List` | `children` 可以是 ID 数组或列表模板。`Card` 也可以用 `child` 指定一个子组件 |
| `Text`、`Markdown` | 分别使用 `text` 和 `content`。卡片内 Markdown 复用聊天渲染器 |
| `Button` | `child` 或 `text` 指定内容，`action.event` 或 `action.functionCall` 指定动作，`enabled` 控制可用性 |
| `Modal` | `trigger` 引用打开入口，`content` 引用弹窗内容。两者使用不同的组件 ID |
| `TextField`、`CheckBox`、`Slider` | `value` 绑定字符串、布尔值或数值。输入先回写，再发送事件 |
| `DateTimeInput` | `enableDate` 与 `enableTime` 至少打开一项。`value` 使用 ISO 日期、时间或日期时间字符串，可绑定 `min` 和 `max` |
| `ChoicePicker` | `mutuallyExclusive` 单选，`multipleSelection` 多选。`options` 中每项含 `label` 和唯一的 `value`。推荐用数组，单选也兼容旧的字符串绑定 |
| `Tabs` | `tabs` 中每项含 `title` 和 `child`，`selectedIndex` 从 0 开始 |
| `Table` | `columns` 为字符串数组，`rows` 为等宽字符串行。最多 24 列、1024 个单元格，含表头 |
| `Divider`、`Icon`、`Image` | 横竖分隔线、内置图标及图片。只加载宿主允许的 HTTPS 图片 |
| `Video`、`AudioPlayer` | `url` 由宿主审核，见[音视频播放](#音视频播放)。`AudioPlayer` 支持 `description`，示例目录也为 `Video` 增加了这个字段 |

列表模板 `{"componentId":"item","path":"/items"}` 按数组逐项展开。`{"path":"name"}` 读取当前项的 `name`，`.` 代表当前值，`../` 可访问上一级路径。以 `/` 开头的属性路径始终从卡片数据根读取。绑定路径使用 JSON Pointer 转义。

`Text.text` 支持 `formatString`、`formatDate`、`formatNumber`、`formatCurrency` 和 `pluralize`。`formatString` 可插入绝对路径 `${/name}` 或当前行的相对路径 `${name}`，也可用一层内置格式化调用，见下文。`styles` 支持常用的颜色、字号、间距、内边距、圆角和布局权重。沿用 AGenUI 的鸿蒙尺寸换算，数字和 `px` 按一半转换，`36px` 对应字号 18。`vp`、`fp` 和布局权重不缩放。

### 表单校验和事件

`TextField`、`CheckBox`、`Slider`、`ChoicePicker`、`DateTimeInput` 和 `Button` 都可声明 `checks`。每条规则包含 `condition` 和 `message`，按顺序显示第一条未通过的提示。输入变更先回写，便于使用新值做校验和更新其他组件。`TextField` 设置 `variant: "obscured"` 时使用密码输入模式，宿主仍需保护原始输入。

在 `updateComponents` 中只发送需要修改的节点。未改动的输入框保留编辑值和校验提示，重新下发输入定义会重置本地输入。替换整个模板数组会清除旧行的临时状态。`changeValue` 和数据绑定会拒绝未知选项、重复项和单选多值，失败时保留原值。

**按钮只检查自身声明的条件。** 提交时必须满足的规则应写进按钮的 `checks`。校验未通过时，卡片显示提示并阻止本次事件。下面的按钮要求昵称长度合规，且用户已经勾选说明。

```json
{
  "id": "submit",
  "component": "Button",
  "child": "label",
  "checks": [
    {
      "condition": { "call": "length", "args": { "value": { "path": "/name" }, "min": 2, "max": 12 } },
      "message": "请填写 2 至 12 个字符的昵称"
    },
    { "condition": { "path": "/agreed" }, "message": "请先勾选已阅读集合说明" }
  ],
  "action": { "event": { "name": "hike.signup", "context": { "name": { "path": "/name" } } } }
}
```

- `required` 检查值是否存在。空字符串、空数组、空对象和空值都不通过。`false` 与 `0` 都算有值，要求勾选时直接使用布尔路径。
- `length` 按 Unicode 码点计数。`numeric` 支持有限数字和十进制数字字符串。两者都可设置包含边界的 `min` 与 `max`。`email` 检查常见邮箱格式。
- `regex` 使用 A2UI 的[正则子集](https://github.com/a2ui-project/a2ui/blob/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/typescript/core/web_core/src/common/regex_subset.ts)。`args.pattern` 为静态字符串，上限为 256 个 Unicode 码点。超限或不在子集内的模式会使规则解析失败。输入超过 4096 个码点时校验不通过。匹配按 Unicode 模式执行，要求整串匹配时请写上 `^` 和 `$`，例如 `^[0-9]{6}$`。参见[路书登记示例](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/resources/rawfile/cards/advanced-form.json)中的字段和提交按钮。
- `and` 和 `or` 接收 `args.values` 数组，`not` 接收 `args.value`。字段校验省略 `args.value` 时取字段当前值。按钮规则中的值需要显式提供。
- 每个控件最多 16 条规则、64 个条件节点，每层逻辑组合接受 2 至 16 个子条件，嵌套深度最多 6。列表模板里的相对路径和错误提示按行区分。`validationError(surfaceId, componentId, scope, true)` 只返回已操作控件的提示，末参数默认 `false`。
- `A2uiClient.capabilities()` 返回当前目录。可以把 `A2uiClient.instruction(['hike.signup'])` 作为模型指令的一部分。指定的事件名只约束提示文本，业务层仍需核对动作来源和参数。

```ts
import { A2uiAction, A2uiActionType, A2uiClient } from '@arkgenie/genui';

function signupEvent(action: A2uiAction): string | undefined {
  if (action.type !== A2uiActionType.PRESS || action.name !== 'hike.signup' ||
    action.surfaceId !== 'signup' || action.componentId !== 'submit') {
    return undefined;
  }
  const message = A2uiClient.actionMessage(action);
  const name = message.action.context['name'];
  if (typeof name !== 'string' || name.trim().length === 0) { return undefined; }
  message.action.context = { 'name': name.trim() };
  return JSON.stringify(message);
}
```

`actionMessage` 将具名 `press` 编码为 v0.9 客户端事件，字段含 `name`、`surfaceId`、`sourceComponentId`、ISO 时间戳和已解析的 `context`。仅复制按钮声明的上下文。发送前应按业务规则筛选字段并重新校验。`change` 和 `functionRequest` 留在本地处理，库没有内置提交请求。

### 确认与异步提交

[行程确认](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/resources/rawfile/cards/basic-modal.json)中，`root` 引用 `review`，页面上只显示入口「查看行程详情」。点击后才显示 `details`。用 `Button` 作入口时仍会检查 `enabled` 和 `checks`，打开动作由组件本地处理。业务事件放在弹窗内的确认按钮上。同一作用域中，正文与 `Modal.trigger` 引用同一个按钮时只显示一个入口。列表中每行仍有自己的入口。

```json
{"id":"review","component":"Modal","trigger":"open","content":"details"}
```

下面的回调可传给 `ChatView.onCardAction`。它只接受行程确认按钮的原始事件，用本地异步函数模拟成功。接入服务端时，在函数中核验参数、发送请求，并只返回允许回写的字段。

```ts
import { A2uiAction, A2uiActionType, A2uiClientMessage, A2uiRendererController } from '@arkgenie/genui';

function confirmTrip(_id: string, event: A2uiAction, card: A2uiRendererController): void {
  if (event.surfaceId !== 'trip' || event.componentId !== 'confirm' ||
    event.type !== A2uiActionType.PRESS || event.name !== 'trip.confirm' || !card.modalContent('trip')) {
    return;
  }
  card.submit(event, async (message: A2uiClientMessage): Promise<Record<string, Object>> => {
    const time = message.action.context['time'];
    if (time !== '周六 10:05') { throw new Error('未知班次'); }
    const patch: Record<string, Object> = {};
    patch['status'] = '已确认 · ' + time;
    return patch;
  }, '行程未保存，请重试。');
}
```

每个 Surface 同时只处理一次提交。`submit` 返回 `Promise<A2uiSubmitStatus>`。

| 状态 | 卡片行为 |
| --- | --- |
| `APPLIED` | 按根对象字段更新数据，关闭弹窗 |
| `BUSY` | 已有请求在执行，跳过重复提交 |
| `FAILED` | 请求失败或回写被拒绝，保留输入，显示宿主提供的提示，按钮可重新提交 |
| `STALE` | 事件已失效或响应迟到，跳过回写 |

请直接传入该卡片最近一次 `press` 的事件对象。按系统返回、点遮罩或关闭按钮都会取消当前弹窗的回写。更新卡片数据、替换组件、卸载视图或切换对话也会使在途结果失效。服务端的请求可能仍会执行，实际业务需由宿主处理超时、取消和幂等。

独立使用时，`openModal(surfaceId, id, scope)` 打开已挂载的弹窗，`dismissModal(surfaceId)` 关闭弹窗，`cancelSubmit(surfaceId)` 丢弃该卡片的提交结果。`ChatView` 自动跟踪会话切换。独立宿主可在提交前用 `setActionGuard` 提供额外的有效性检查。

### 自定义叶组件

在创建页面时注册一次。组件由宿主编译，消息只提供名称和数据。以下代码接收 [高铁示例](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/resources/rawfile/cards/journey.json) 的座席和票价，完整样式见 [DemoCatalog.ets](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/ets/pages/DemoCatalog.ets)。

```ts
import { A2uiComponentContext, ComponentCatalog } from '@arkgenie/genui';

@Builder
function fareBadge(context: A2uiComponentContext): void {
  Text(String(context.props['seat'] ?? '') + ' · ¥' + String(context.props['price'] ?? '—'))
}

function createCatalog(): ComponentCatalog {
  const catalog = new ComponentCatalog();
  catalog.registerComponent('FareBadge', wrapBuilder(fareBadge), ['seat', 'price']);
  return catalog;
}
```

把 `createCatalog()` 的返回值保存为页面字段，传给 `ChatView({ controller: this.chat, enableCards: true, cardCatalog: this.catalog })`。独立渲染时用 `new A2uiRendererController(this.catalog)`。使用 `A2uiClient.instruction(events, this.catalog)` 可同时告知模型可用组件和字段。

```json
{"id":"fare","component":"FareBadge","seat":"二等座","price":{"path":"/price"}}
```

通过 `registerComponent` 注册的叶组件不能覆盖内置类型，也不接收子组件或动作定义。`context` 提供 `surfaceId`、`componentId`、列表项 `scope` 和本次解析的 `props`。只传递注册字段里的字符串、数字和布尔值。未注册的类型或未声明的属性会使该卡片回退到原文。切换一组组件时，给 `ChatView` 传入新的目录实例。

### 可交互网格

[放映设置](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/resources/rawfile/cards/native-grid.json)用三个滑块和一个按钮。与叶组件不同，网格由渲染器展开子节点，滑块通过现有的输入通道更新绑定。两个扩展都需要显式注册。

```ts
import { A2uiClient, ComponentCatalog } from '@arkgenie/genui';

function createCatalog(): ComponentCatalog {
  const catalog = new ComponentCatalog();
  catalog.registerGrid();
  catalog.registerSlider();
  return catalog;
}

const catalog = createCatalog();
const instruction = A2uiClient.instruction(['grid_button_clicked'], catalog);
```

将同一个 `catalog` 传给 `ChatView.cardCatalog` 或 `new A2uiCardStream(catalog)`。调用 `A2uiClient.capabilities(catalog)` 可以确认已注册的名称。使用离线示例中的组件名时保留默认注册参数。

- `CustomGrid` 的 `children` 接受 1 到 4 个不同的组件 ID。标题和说明可选。可用宽度小于 440 vp 时显示一列，其余情况显示两列。
- `CustomSlider` 使用 `label`、`value`、`min` 和 `max`。默认范围为 0 到 100。把 `value` 绑定到数据路径可联动显示。列表内用当前行相对路径写回，跨行写入会被拒绝。
- 点击「应用设置」时，`grid_button_clicked` 的上下文只有 `vol` 和 `bright`。对比度通过嵌套在 `Card` 中的滑块修改，仅在本机显示。

### 音视频播放

`allowMedia(url, kind)` 和图片授权分开，默认拒绝。只有卡片接收完整、用户点击播放且宿主允许地址时才会加载。`kind` 为 `audio` 或 `video`。回调要保持无副作用，渲染和实际播放前都可能调用。

```ts
import { A2uiLocalMedia } from '@arkgenie/genui';

function allowMedia(url: string, kind: string): boolean | A2uiLocalMedia {
  if (kind === 'audio' && url === 'https://media.example.org/lake.m4a') {
    return { audio: 'media/lake.m4a' };
  }
  if (kind === 'video' && url === 'https://media.example.org/sunset.mp4') {
    return { video: $rawfile('media/sunset.mp4') };
  }
  return false;
}
```

将压缩包里的 `entry/src/main/resources/rawfile/media/` 复制到应用模块的同名路径，再给 `ChatView` 或 `A2uiSurfaceView` 设置 `allowMedia`。上例把两个指定的 HTTPS 地址映射到应用内的语音和静音短片。打开[视频弹窗](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/resources/rawfile/cards/movie.json)或[播客](https://github.com/GeorgeGcs/ArkGenie/blob/v1.4.0/entry/src/main/resources/rawfile/cards/podcast.json)即可离线体验。不要直接将消息里的路径当成本地资源路径。

播放在线资源时，由宿主检查 URL、资源类型和访问权限，对准许的 HTTPS 资源返回 `true`，其余返回 `false`。在线播放需要 `ohos.permission.INTERNET`。未授权时保留文字说明，加载失败后可点击重试。

同一聊天视图的音视频互斥。切换内容、退出弹窗、离开可见区域、切换会话或应用进入后台时会停止对应的播放器。独立渲染多张卡片时，可将同一个 `new A2uiPlayback()` 传给各个 `A2uiSurfaceView.playback`。独立接收分片时，设置 `mediaReady: false`，通过 `end()` 校验后再启用，并在宿主切换会话时调用 `playback.stop()`。

### 日期和格式化

`DateTimeInput` 的日期、纯时间和组合模式分别使用 `2027-01-02`、`16:00` 和 `2027-01-02T08:30:00`。未选择时用空字符串，界面精确到分钟。`min` 和 `max` 与控件使用相同模式。组合模式保留原值中的 `Z` 或数字偏移，按输入的钟面时间显示，不跨时区换算。`formatDate` 可使用 `yyyy-MM-dd HH:mm`、`E, MMM d` 等模式，月份和星期名称为英文。

```json
{
  "id": "summary",
  "component": "Text",
  "text": {
    "call": "formatString",
    "args": { "value": "${formatDate(value: ${/start}, format: 'M 月 d 日 HH:mm')} 集合，${/end} 返程" }
  }
}
```

模板最长 8192 个 UTF-16 单元、最多 64 处插值，输出最多 16384 个单元。内置调用的 `value` 使用路径绑定。校验只允许上述规则，格式化仅执行内置函数。诸如 `openUrl` 的函数请求交给宿主处理。

### 分片与降级

- `new A2uiCardStream(catalog)` 接收单张卡片的增量文本。逐段调用 `feed(chunk)`，最后调用 `end()`。成功后检查 `deleted`，再用 `controller` 和 `surfaceId` 渲染。异常时丢弃本次实例。示例的调试页仅在整张卡片通过校验后替换上次预览。
- `ChatContentParser.update(content, streaming, cardOnly)` 接收累计正文。`cardOnly` 默认为 `false`。已有结构化消息可用 `MessageContentType.CARD`，此时无需代码围栏。普通 JSON 代码块和用户输入不会变成可交互卡片。
- `A2uiStream.feed(chunk)` 接收增量文本，支持 JSON 对象、数组、相邻对象和换行分隔的消息。`end()` 检查是否完整。每次回调交付一个完整 JSON 对象或数组，可交给 `controller.applyJson()`。
- 一条回复最多处理 8 个卡片围栏。每个围栏只接受一个 `surfaceId`，上限为 262144 个 UTF-16 单元和 256 条操作。生成中可以预览，围栏完整后才接受操作。格式错误、超限或中途停止的未完成卡片显示为代码。
- 同一个 `ChatView` 中，消息滚出视口或切换会话后再返回，卡片保留输入和选择。重新生成回复时会重建该条消息的卡片。会话快照保存消息正文，应用重启后从原始消息恢复卡片。需要长期保存的选择由宿主另行记录。
- 使用 `ChatTheme.reading()` 时，未能解析的卡片会显示「查看原文」。点开可查看已接收的内容。未完成的卡片不会触发交互。

## 独立使用控制器

```ts
import { A2uiRendererController } from '@arkgenie/genui';

const controller = new A2uiRendererController();
const errors = controller.applyJson(JSON.stringify([
  { op: 'createSurface', surfaceId: 'main' },
  {
    op: 'upsertComponent',
    surfaceId: 'main',
    component: {
      id: 'hello',
      type: 'text',
      props: { text: 'Hello' },
      children: []
    }
  }
]));
```

`applyJson()` 返回错误字符串数组。解析或校验失败时，宿主可据此显示错误；一组操作按顺序应用，不提供事务回滚。

### 本地 `op` 操作

| 操作 | 参数 |
| --- | --- |
| `createSurface` | `surfaceId` |
| `upsertComponent` | `surfaceId`、`component` |
| `updateData` | `surfaceId`、`data`（合并），或 `path` 与 `value`（局部替换） |
| `removeComponent` | `surfaceId`、`componentId` |
| `removeSurface` | `surfaceId` |

组件包含 `id`、`type`、`props` 和子组件 ID 数组 `children`。

## 组件图边界

`A2uiSurfaceStore` 在提交组件变更前校验候选组件图：拒绝自环、可达互环和与其他根节点断开的孤立环。使用非递归拓扑排序检查整个 Surface，并按 DAG 的最长路径计算深度（共享子节点合法）。固定安全默认值由导出的 `A2uiGraphLimits` 描述：

- `MAX_DEPTH = 64`：根节点计为第 1 层，最多 64 层已存在的组件。
- `MAX_COMPONENTS = 1024`：每个 Surface 最多 1024 个组件，含当前未挂到其他节点上的组件；覆盖已有 ID 不增加计数。
- `MAX_CHILDREN = 128`：每个组件最多 128 个子引用（包括尚未存在的 ID）；同一 `children` 数组不允许重复 ID，避免重复渲染键。整个 Surface 的边数因此最多 131072 条。
- `MAX_RENDER_NODES = 4096`：从所有根沿子引用展开后的组件实例总数最多 4096；共享子节点按每条到达路径分别计数，通过拓扑动态规划计算，不实际展开。此限制阻止少量节点构成的多层共享 DAG 指数级放大渲染工作量。对不渲染子节点的叶类型也保守计入其声明子引用。

允许 `children` 引用尚未到达的组件，缺失节点暂不计入图深度；后续补齐时重新校验。单条被拒绝的操作不会改变已有组件、根节点或数据，也不会隐式创建空 Surface；批量消息仍按顺序执行，不回滚其他已成功的操作。

`A2uiLayout` 展开模板时再次检查祖先路径和深度。列表最多展开 128 项，重复项、选项和表格单元格都计入 4096 个实例的预算。超限更新会保留原有布局和数据。

## 本地操作的组件目录

`op` 格式可使用 `text`、`markdown`、`button`、`buttonGroup`、`card`、`column`、`row`、`input`、`list`、`divider`、`progress`、`badge`、`image`、`spacer`、`datePicker`、`checkbox`、`slider`、`icon` 和 `confirm`。页签、表格和选择器的结构化定义请使用 v0.9 消息。

`ComponentCatalog` 检查组件类型和属性名。渲染自定义组件请使用 [`registerComponent`](#自定义叶组件) 同时提供视图和允许的字段。宿主仍需检查业务字段的类型和取值。

单独使用控制器时，调用 `setActionListener()` 接收动作。手动构造 `A2uiAction` 时需带上 `surfaceId`。

## 本地操作的数据绑定与局部更新

属性可使用单字段对象 `{ "@path": "/user/name" }` 或 `{ "path": "/user/name" }` 绑定当前 Surface 的数据。路径使用 JSON Pointer，支持 `~1` 表示斜杠、`~0` 表示波浪线，以及数组下标；不支持相对路径、函数表达式或模板循环。

```json
[
  { "op": "createSurface", "surfaceId": "profile", "data": { "user": { "name": "Alice" } } },
  { "op": "upsertComponent", "surfaceId": "profile", "component": {
    "id": "name", "type": "text", "props": { "text": { "@path": "/user/name" } }, "children": []
  } },
  { "op": "upsertComponent", "surfaceId": "profile", "component": {
    "id": "editor", "type": "input", "props": { "value": { "path": "/user/name" } }, "children": []
  } },
  { "op": "updateData", "surfaceId": "profile", "path": "/user/name", "value": "Bob" }
]
```

最后一条消息只替换数据，原组件和兄弟字段保留。绑定路径缺失时按属性默认值显示；布尔属性要求布尔值，数字属性接受有限数值或数字字符串。输入框 change 会先更新绑定路径，再通知宿主，其他引用同一路径的组件随版本更新读取新值。独立使用控制器时可调用 `changeValue(surfaceId, componentId, value)`，返回错误数组。

`path: ""` 替换整个数据根，值必须是对象；`path: "/"` 指空字符串键。数组使用规范的非负下标，末尾 `-` 可追加；不创建稀疏数组。不传 `path` 时保留原 `data` 顶层合并行为；路径更新必须提供 `value`，`null` 是合法值，省略它不代表删除。

数据更新在副本上校验后提交，失败保留旧数据，也不会新建空 Surface。数据限制为深度 32、最多 10000 个值、字符串与键合计 1048576 个 UTF-16 单元；拒绝循环/共享对象引用、非 JSON 值，以及 `__proto__`、`constructor`、`prototype` 键或路径段。查询只读取自有属性。

`store.resolve(surfaceId, componentId, property)` 可供自定义视图读取解析后的属性。这里的路径规则适用于本地 `op` 格式。

## 复用 Markdown 渲染器

`A2uiSurfaceView.enableKeyboardOnFocus` 默认开启。使用外接键盘或扫码设备时，设为 `false` 可以让键盘导航获得焦点的文本框保持软键盘收起。用户直接点按输入框仍可唤起软键盘。

`A2uiSurfaceView.markdownBuilder` 允许宿主复用已有 Markdown 组件，未提供时以纯文本显示。示例工程接入 `@arkgenie/chat-ui` 的渲染器，genui 模块不额外依赖它。

```ts
@Builder
renderMarkdown(content: string): void {
  MarkdownRenderer({ content })
}

// 在宿主组件的 build() 中：
A2uiSurfaceView({
  controller: this.controller,
  surfaceId: 'profile',
  markdownBuilder: this.renderMarkdown
})
```

`markdown` 组件的 `text` 或 `content` 也可绑定数据路径。宿主需从 `@arkgenie/chat-ui` 导入 `MarkdownRenderer`，并自行处理链接事件。

`@arkgenie/core` 还导出了一个使用 `surface.create`、`component.upsert`、`data.update` 操作名的解析器。它与本文的 genui 消息格式不同，接入渲染器时请使用 genui 的解析器和类型。
