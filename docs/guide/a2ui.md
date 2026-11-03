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

## 组件目录

内置类型为 `text`、`markdown`、`button`、`buttonGroup`、`card`、`column`、`row`、`input`、`list`、`divider`、`progress`、`badge`、`image`、`spacer`、`datePicker` 和 `confirm`。

`ComponentCatalog` 检查组件类型；配置了属性列表的类型只接受列表内的属性。目录注册与 ArkUI 渲染映射分别实现，注册新类型后仍需提供对应视图。当前校验不等同于完整的属性类型 schema 校验。

宿主通过 `setActionListener()` 接收交互事件，并转换成业务请求。组件消息不包含可执行脚本；业务操作授权和资源地址检查由宿主处理。

`@arkgenie/core` 还导出了一个使用 `surface.create`、`component.upsert`、`data.update` 操作名的解析器。它与本文的 genui 消息格式不同，接入渲染器时请使用 genui 的解析器和类型。
