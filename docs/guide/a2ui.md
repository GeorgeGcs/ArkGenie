# 消息格式与组件目录

`@arkgenie/genui` 把 JSON 消息渲染成 ArkUI 组件。可以在对话里显示卡片，也可以单独使用 `A2uiSurfaceView`。支持 A2UI v0.9 的一部分消息和原有的 `op` 格式。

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
| `TextField`、`CheckBox`、`Slider` | `value` 绑定字符串、布尔值或数值。输入先回写，再发送事件 |
| `ChoicePicker` | `options` 中每项含 `label` 和 `value`。`variant: "multipleSelection"` 启用多选 |
| `Tabs` | `tabs` 中每项含 `title` 和 `child`，`selectedIndex` 从 0 开始 |
| `Table` | `columns` 为字符串数组，`rows` 为等宽字符串行。最多 24 列、1024 个单元格，含表头 |
| `Divider`、`Icon`、`Image` | 横竖分隔线、内置图标及图片。只加载宿主允许的 HTTPS 图片 |

列表模板 `{"componentId":"item","path":"/items"}` 按数组逐项展开。`{"path":"name"}` 读取当前项的 `name`，`.` 代表当前值，`../` 可访问上一级路径。以 `/` 开头的属性路径始终从卡片数据根读取。绑定路径使用 JSON Pointer 转义。

`Text.text` 支持 `formatString`、`formatNumber`、`formatCurrency` 和 `pluralize` 的本地格式化子集。`formatString` 只插入形如 `${/name}` 的绝对路径标量。`styles` 支持常用的颜色、字号、间距、内边距、圆角和布局权重。沿用 AGenUI 的鸿蒙尺寸换算，数字和 `px` 按一半转换，`36px` 对应字号 18。`vp`、`fp` 和布局权重不缩放。

### 分片与降级

- `ChatContentParser.update(content, streaming, cardOnly)` 接收累计正文。`cardOnly` 默认为 `false`。已有结构化消息可用 `MessageContentType.CARD`，此时无需代码围栏。普通 JSON 代码块和用户输入不会变成可交互卡片。
- `A2uiStream.feed(chunk)` 接收增量文本，支持 JSON 对象、数组、相邻对象和换行分隔的消息。`end()` 检查是否完整。每次回调交付一个完整 JSON 对象或数组，可交给 `controller.applyJson()`。
- 一条回复最多处理 8 个卡片围栏。每个围栏只接受一个 `surfaceId`，上限为 262144 个 UTF-16 单元和 256 条操作。生成中可以预览，围栏完整后才接受操作。格式错误、超限或中途停止的未完成卡片显示为代码。
- 同一消息滚出视口再返回时保留卡片操作。会话快照保存消息正文，应用重启后从原始消息恢复卡片。需要长期保存的选择由宿主另行记录。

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

`ComponentCatalog` 检查组件类型；配置了属性列表的类型只接受列表内的属性。目录注册与 ArkUI 渲染映射分别实现，注册新类型后仍需提供对应视图。当前校验不等同于完整的属性类型 schema 校验。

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
