# 主机侧回归测试

在仓库根目录使用 Node.js 22+：

```sh
npm install
npm test
npm run check:core
```

若已有全局 TypeScript，可直接运行 `npm test`；测试器先尝试本地 TypeScript，再尝试 `ARKGENIE_TYPESCRIPT_PATH` 环境变量和全局安装。测试不需要 API Key、模拟器或设备。

测试通过 TypeScript 转译 ETS 源码，剥离 `@ObservedV2`、`@Trace` 和 `@Computed` 装饰器，使用确定性虚拟时钟和 Preferences API 替身。平台替身模拟缓存与磁盘分离，并支持分阶段 flush 故障注入。

覆盖连续流式窗口、停止/错误保留尾部、取消后迟到回调、重试、会话切换、同步 Transport、快照恢复、写入合并、并发 flush、长中文和 emoji、损坏恢复及失败重试。包含 Controller 停止后落盘再重开的集成用例。

同时覆盖历史重试的上下文边界、整轮上下文裁剪、UI 与快照的独立节流、SSE 旧连接隔离、UTF-8 分包、心跳超时、HTTP 重试分类、取消及同步异常资源清理、并行工具参数聚合，以及 Markdown 每字符增量解析与完整解析的一致性。网络和解码 API 使用主机替身，不连接真实服务。

另覆盖部分删除后的恢复屏障、删除提交两阶段失败/重试、同步 SessionStore 异常下停止/完成/错误清理、草稿忙碌/拒收保护，以及 GenUI 图环/深度/规模校验和 Surface 动作来源。Composer/渲染器的 DSL 接线采用源契约检查，纯逻辑运行真实 ETS 转译代码；这些断言不代表输入法或 ArkUI 渲染已在设备上验收。

`check:core` 对 Controller、Preferences 适配器、GenUI 模型和 Composer 提交纯逻辑及依赖做 TypeScript strict 检查，平台声明只保留使用到的 SDK 签名。

SSE 解析回归覆盖多行数据、逐字符分片、LF/CRLF/CR、BOM、空事件、字段空白、缓冲上限、EOF 与旧网关行模式。Transport 用例同时覆盖事件元数据、服务端 retry、解析失败和模型错误响应。

Markdown 用例覆盖行内样式、链接目标、匹配长度不同的代码标记、围栏缩进和逐字符更新。绑定用例执行 JSON Pointer、数据副本更新及 RendererController 的真实非 UI 代码，验证输入回写先于 change 事件；不模拟 ArkUI Span 布局或设备输入行为。模型及解析器的 strict 类型检查统一由 `check:core` 执行。

这些检查不验证 ArkUI 响应式行为、ArkTS 严格语法兼容性、真实 Preferences 文件系统或设备生命周期。ArkTS 编译由 DevEco 构建检查，设备行为需在目标设备上测试。

## Markdown 与卡片

`card-actions.test.cjs` 覆盖弹窗引用、列表项作用域、注册属性、提交来源、并发拦截和迟到响应。`playground.test.cjs` 对照聊天和独立预览的分片结果，并验证模板草稿、事件记录、换班与超时重试。

`markdown-table.test.cjs` 对比逐字符输入和一次解析的结果，覆盖表格分隔行、行内代码、转义、任务列表和容量限制。`card-stream.test.cjs` 覆盖 JSON 分片、围栏闭合、中途取消、同一回复多卡片和示例事件。`agenui.test.cjs` 覆盖 v0.9 组件图、模板路径、选择器、格式化、局部更新和事件参数。

如需验证 [AGenUI 示例](https://github.com/AGenUI/AGenUI/tree/66333730bdd934694caa99bc3c42fa0796438bf7)，在仓库外检出该版本，然后在 ArkGenie 根目录运行以下命令。

```sh
node tests/verify-agenui.cjs ../AGenUI
```

脚本从 `samples/protocols` 读取 12 个场景，从 Playground 读取 17 个组件示例，另检查数据先到、输入框和复选框同步 3 个交互样例。它会解析分片、展开组件树、读取属性、开关弹窗并触发本地事件。界面布局和触摸操作可在模拟器中按[快速开始](../docs/guide/quick-start.md)复测。

`markdown-preview.test.cjs` 覆盖临时补齐、取消后恢复、链接边界、标题、分隔线、算式和删除线。`form.test.cjs` 验证表单提示、嵌套列表、事件和模型指令。`card-time.test.cjs` 验证日期范围、分钟精度、时区、模板与格式化。

`demo-gallery.test.cjs` 从首页配置逐项检查示例回复，覆盖空会话复用、阅读主题独立性和卡片输入的生命周期。切换渲染器、键盘输入、原生日期弹窗和卡片排版需要在设备或模拟器上验证。

## A2UI 官方样例

在仓库外检出 [A2UI 参考版本](https://github.com/a2ui-project/a2ui/tree/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/catalogs/basic/v0_9/examples)，在 ArkGenie 根目录执行下列命令。脚本只触发本地动作，标准输出是可独立校验的事件 JSON。

```sh
node -e "require('fs').mkdirSync('build',{recursive:true})"
node tests/verify-a2ui.cjs ../a2ui > build/actions.json
```

脚本逐份检查 v0.9 Basic 目录。40 份示例可分片解析、展开组件树并读取绑定。另有 4 份明确校验拒绝原因，涉及自定义正则、自定义原生网格和音视频组件。额外检查弹窗打开与关闭、登录校验、按钮上下文、列表定价、活动日期、航班时间和邀请函更新。这个统计只覆盖协议与本地交互，未逐个比对系统界面。

可在安装了 `jsonschema[format]` 的 Python 环境中用官方 Schema 校验上述事件。

```python
from pathlib import Path
import json
from jsonschema import Draft202012Validator, FormatChecker

schema = Path('../a2ui/specification/v0_9/json/client_to_server.json')
validator = Draft202012Validator(json.loads(schema.read_text(encoding='utf-8')), format_checker=FormatChecker())
events = json.loads(Path('build/actions.json').read_text(encoding='utf-8-sig'))
for event in events:
    validator.validate(event)
```
