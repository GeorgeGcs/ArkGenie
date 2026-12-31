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

[markdown-it 15.3.0](https://github.com/markdown-it/markdown-it/tree/7963b5fbc017ae56a0439675433b39581fd83619) 的 CommonMark 样本可单独复测。检出包含该提交的仓库，在 ArkGenie 根目录执行以下命令。

```sh
node tests/verify-markdown.cjs ../markdown-it
```

脚本逐个比较 652 份样本的 14,166 个非空前缀，检查分片追加与一次解析的分块是否相同。另取 108 个可映射为原生 Span 的单行段落，逐字符核对粗体、斜体、行内代码和链接。106 个与样本一致，另外两个网址含反斜杠，按链接策略显示为普通文本。这两组数据只覆盖上述行为。

`card-actions.test.cjs` 覆盖弹窗引用、列表项作用域、注册属性、提交来源、并发拦截和迟到响应。`playground.test.cjs` 对照聊天和独立预览的分片结果，并验证模板草稿、事件记录、换班与超时重试。

`markdown-table.test.cjs` 对比逐字符输入和一次解析的结果，覆盖表格分隔行、行内代码、转义、任务列表和容量限制。`card-stream.test.cjs` 覆盖 JSON 分片、围栏闭合、中途取消、同一回复多卡片和示例事件。`agenui.test.cjs` 覆盖 v0.9 组件图、模板路径、选择器、格式化、局部更新和事件参数。

如需验证 [AGenUI 示例](https://github.com/AGenUI/AGenUI/tree/66333730bdd934694caa99bc3c42fa0796438bf7)，在仓库外检出该版本，然后在 ArkGenie 根目录运行以下命令。

```sh
node tests/verify-agenui.cjs ../AGenUI
```

脚本从 `samples/protocols` 读取 12 个场景，从 Playground 读取 17 个组件示例，另检查数据先到、输入框和复选框同步 3 个交互样例。它会解析分片、展开组件树、读取属性、开关弹窗并触发本地事件。界面布局和触摸操作可在模拟器中按[快速开始](../docs/guide/quick-start.md)复测。

`markdown-preview.test.cjs` 覆盖临时补齐、取消后恢复、链接边界、标题、分隔线、算式和删除线。`form.test.cjs` 验证表单提示、嵌套列表、事件和模型指令。`card-time.test.cjs` 验证日期范围、分钟精度、时区、模板与格式化。

`markdown-reading.test.cjs` 检查增量表格、文本缓存、行内样式、引用与脚注、图片授权、选区分页和复制回调。`card-extensions.test.cjs` 和 `card-regex.test.cjs` 检查网格与滑块的显式注册、跨行隔离、弹窗共享按钮和正则子集。`media-playback.test.cjs` 用播放器替身检查异步创建、进度、释放、重试和过期回调。实际解码和播放需要在设备上验证。

`demo-gallery.test.cjs` 从首页配置逐项检查示例回复，覆盖空会话复用、阅读主题独立性和卡片输入的生命周期。切换渲染器、键盘输入、原生日期弹窗和卡片排版需要在设备或模拟器上验证。

## A2UI 官方样例

### Basic 1.0

单独检出 [A2UI 93730e5](https://github.com/a2ui-project/a2ui/tree/93730e57acf2d653f9b572da1d2ed094840c03d7)，在 ArkGenie 根目录运行以下命令。脚本从外部仓库读取输入，标准输出为逐例统计及按钮事件 JSON。

```sh
node tests/verify-basic-v1.cjs ../a2ui
```

脚本检查 43 份样例的 126 条命令、577 个组件定义、684 个展开实例。按 1、11、64 个字符和变长分片分别送入控制器与对话解析器。30 个按钮包含两个本地弹窗入口和一条被拦截的密码事件，另有 27 条可编码事件。控件布局、焦点和图表绘制需在 ArkUI 上另行验证。

`basic-profiles.test.cjs` 另测版本混用、根替换、数组删除、数据同步和事件策略。`ride.test.cjs` 覆盖图表与列表、连续调参和异步确认。`markdown-regions.test.cjs` 检查混排、文内跳转和表格导出。

### Basic v0.9

在仓库外检出 [A2UI 参考版本](https://github.com/a2ui-project/a2ui/tree/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/catalogs/basic/v0_9/examples)，在 ArkGenie 根目录执行下列命令。脚本只触发本地动作，标准输出是可独立校验的事件 JSON。

```sh
node -e "require('fs').mkdirSync('build',{recursive:true})"
node tests/verify-a2ui.cjs ../a2ui > build/actions.json
```

脚本使用原始消息验证 43 份 Basic 示例。`native-grid` 还需要 `registerGrid()` 和 `registerSlider()`。脚本检查默认目录拒绝这份扩展，再用注册后的目录运行它，共 44 份。测试覆盖控制器、JSON 与 JSONL、调试预览和聊天混排。按 1、11、64 个 UTF-16 单元及随机长度分片，检查围栏闭合前的状态、列表绑定和 6 条本地按钮事件。播放地址只在本机读取，脚本不下载示例媒体。

同一份 A2UI 检出也可以运行 `regex_subset.test.ts` 中的 257 个用例。脚本核对固定提交及文件内容，随后用项目中的分析器运行上游测试。

```sh
node tests/verify-regex.cjs ../a2ui
```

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
