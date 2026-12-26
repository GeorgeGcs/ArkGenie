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
