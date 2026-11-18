# 消息格式与组件目录

`@arkgenie/genui` 将声明式组件数据映射为 ArkUI 视图。消息使用 `op` 和 `surfaceId` 标识操作及所属界面；本文描述本库支持的格式，不代表完整 A2UI 协议兼容性。

## 创建界面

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

## 支持的操作

| 操作 | 参数 |
| --- | --- |
| `createSurface` | `surfaceId` |
| `upsertComponent` | `surfaceId`、`component` |
| `updateData` | `surfaceId`、`data` |
| `removeComponent` | `surfaceId`、`componentId` |
| `removeSurface` | `surfaceId` |

组件包含 `id`、`type`、`props` 和子组件 ID 数组 `children`。

### 组件图边界

`A2uiSurfaceStore` 在提交单条操作前校验候选组件图：拒绝自环、可达互环和与其他根节点断开的孤立环。使用非递归拓扑排序检查整个 Surface，并按 DAG 的最长路径计算深度（共享子节点合法）。固定安全默认值由导出的 `A2uiGraphLimits` 描述：

- `MAX_DEPTH = 64`：根节点计为第 1 层，最多 64 层已存在的组件。
- `MAX_COMPONENTS = 1024`：每个 Surface 最多 1024 个组件，含当前未挂到其他节点上的组件；覆盖已有 ID 不增加计数。
- `MAX_CHILDREN = 128`：每个组件最多 128 个子引用（包括尚未存在的 ID）；同一 `children` 数组不允许重复 ID，避免重复渲染键。整个 Surface 的边数因此最多 131072 条。
- `MAX_RENDER_NODES = 4096`：从所有根沿子引用展开后的组件实例总数最多 4096；共享子节点按每条到达路径分别计数，通过拓扑动态规划计算，不实际展开。此限制阻止少量节点构成的多层共享 DAG 指数级放大渲染工作量。对不渲染子节点的叶类型也保守计入其声明子引用。

允许 `children` 引用尚未到达的组件，缺失节点暂不计入图深度；后续补齐时重新校验。单条被拒绝的操作不会改变已有组件、根节点或数据，也不会隐式创建空 Surface；批量消息仍按顺序执行，不回滚其他已成功的操作。

`A2uiSurfaceView` 另外检查每条渲染分支的祖先 ID 与 64 层深度上限，遇到循环或超深分支时跳过该节点，避免外部修改可变 Surface 后造成无限递归。不同分支共享同一个子节点不会被误判为环。

## 组件目录

内置类型为 `text`、`markdown`、`button`、`buttonGroup`、`card`、`column`、`row`、`input`、`list`、`divider`、`progress`、`badge`、`image`、`spacer`、`datePicker` 和 `confirm`。

`ComponentCatalog` 检查组件类型；配置了属性列表的类型只接受列表内的属性。目录注册与 ArkUI 渲染映射分别实现，注册新类型后仍需提供对应视图。当前校验不等同于完整的属性类型 schema 校验。

宿主通过 `setActionListener()` 接收交互事件，并转换成业务请求。`A2uiAction` 的必需字段为 `surfaceId`、`type`、`componentId`，可选字段为 `name`、`value`。按钮 press、确认/取消、输入 change 和日期 change 均携带触发视图的 `surfaceId`；不同 Surface 可复用组件 ID，宿主应使用 `surfaceId` + `componentId` 定位来源。直接构造 `A2uiAction` 或调用 `emitAction()` 的接入方需补齐 `surfaceId`（API 类型变更）。

组件消息不包含可执行脚本；业务操作授权和资源地址检查由宿主处理。

离线回归命令：`node --test tests/genui.test.cjs`。测试使用现有 ETS loader 执行模型和纯逻辑渲染 guard；ArkUI DSL 仅检查有限的递归接线与动作字段源契约，不等同于 ArkTS/DevEco 编译或真机渲染验证。

`@arkgenie/core` 还导出了一个使用 `surface.create`、`component.upsert`、`data.update` 操作名的解析器。它与本文的 genui 消息格式不同，接入渲染器时请使用 genui 的解析器和类型。
