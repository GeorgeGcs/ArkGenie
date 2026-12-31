# Third-party notices

## eventsource-parser

- Upstream: https://github.com/rexxars/eventsource-parser
- Version: `v3.0.6`, `src/parse.ts`
- Source SHA-256: `65b6a2d59c455587c764e6bbfde4b1d1b5685cb395fe480004023990f06384bf`
- Copyright (c) 2025 Espen Hovlandsdal <espen@hovlandsdal.com>
- License: MIT. The full text is included in [core resources](core/src/main/resources/rawfile/third_party/eventsource-parser.LICENSE) and packaged with the library.

`core/src/main/ets/transport/SseParser.ets` adapts the upstream line splitting and event field processing to an ArkTS class. Changes include decoded Unicode BOM handling, buffer limits, EOF handling for a pending CR, and an optional legacy data-line mode. Unknown fields and invalid retry values are ignored. Event IDs describe individual parsed events; this API does not implement browser EventSource reconnection or Last-Event-ID persistence.

## markdown-it

- Upstream: https://github.com/markdown-it/markdown-it/tree/14.1.0
- Version: `14.1.0`, `lib/rules_inline/backticks.mjs`, `escape.mjs`, and `lib/rules_block/fence.mjs`.
- Copyright (c) 2014 Vitaly Puzrin, Alex Kocharin.
- License: MIT, included in [chat-ui resources](chat-ui/src/main/resources/rawfile/third_party/markdown-it.LICENSE).

`MarkdownInlineParser.ets` adapts the exact-run code span scanner, failed-backtick cache, content normalization and ASCII punctuation escapes. The `CodeFence` scanner in `StreamingMarkdownParser.ets` adapts the marker run, indentation limit and closing-tail checks to keep their state across chunks. The native renderer does not execute HTML.

The [15.3.0 inline rules](https://github.com/markdown-it/markdown-it/tree/7963b5fbc017ae56a0439675433b39581fd83619/src/rules_inline) supply the text scanning, delimiter pairing, emphasis, autolink, link and image logic in `MarkdownInlineParser.ets`, `MarkdownEmphasis.ets` and `MarkdownLinks.ets`. The destination and title helpers and `rules_block/reference.ts` were adapted for bounded native spans and a message-local reference map. The same authors and MIT license apply.

## Streaming paragraphs, tables and footnotes

- [Ant Design X, useStreaming.ts](https://github.com/ant-design/x/blob/5ccd052c164580d3b1d104f2645674854cd0633b/packages/x-markdown/src/XMarkdown/hooks/useStreaming.ts). Copyright (c) 2015-present Ant UED. [MIT](chat-ui/src/main/resources/rawfile/third_party/Ant-Design-X.LICENSE). `StreamingMarkdownParser` adapts `feedTableState` to freeze the header and reuse complete rows after the delimiter newline.
- [streaming-markdown, smd.js](https://github.com/thetarnav/streaming-markdown/blob/6beb92d991ed5a16f62cdfefac739b6eee45555f/smd.js). Copyright (c) 2024 Damian Tarnawski. [MIT](chat-ui/src/main/resources/rawfile/third_party/streaming-markdown.LICENSE). Plain runs use the append strategy of `parser_write` and `add_text` with immutable snapshots.
- [Incremark, FootnoteManager.ts](https://github.com/kingshuaishuai/incremark/blob/fa5157c4388e3b0fe34f3cc61968cb66016624b2/packages/core/src/parser/manager/FootnoteManager.ts). Copyright (c) 2025 wangyishuai. [MIT](chat-ui/src/main/resources/rawfile/third_party/Incremark.LICENSE). `MarkdownDocument` caches references on completed blocks and recomputes their order across Markdown segments.

## jsonpointer

- Upstream: https://github.com/janl/node-jsonpointer/tree/v5.0.1
- Version: `5.0.1`, `jsonpointer.js`.
- Copyright (c) 2011-2015 Jan Lehnardt <jan@apache.org> & Marc Bachmann <https://github.com/marcbachmann>.
- License: MIT, included in [genui resources](genui/src/main/resources/rawfile/third_party/jsonpointer.LICENSE).

`JsonPointer.ets` adapts path compilation, tilde decoding, lookup and setter traversal to ArkTS. It adds strict escape/array-index checks, own-property-only reads, decoded reserved-segment rejection, and path/array limits. Surface updates apply the setter to a validated data copy. Data binding follows the path-based model described by [A2UI](https://github.com/a2ui-project/a2ui/blob/main/specification/v1_0/docs/a2ui_protocol.md); the supported subset is documented in the [component guide](docs/guide/a2ui.md).

## ArkMark

[ArkMark](https://gitcode.com/QZRuoCheng/ArkMark) by QZRuoCheng, revision `86f8f4560e47222a027d4810cdd48708d94f0d6d`, is licensed under [Apache-2.0](chat-ui/src/main/resources/rawfile/third_party/ArkMark.LICENSE).

`MarkdownTable.ets` adapts the cell splitting, alignment and task marker rules from `markdown/src/main/ets/parser/MarkdownParser.ets`. The native parser handles escaped separators and matching code spans, limits cell counts and rechecks incomplete table delimiters during streaming.

`StreamingMarkdownParser.ets` and `MarkdownInlineParser.ets` also adapt ArkMark's thematic break, heading suffix and strikethrough rules to streamed blocks and native spans. The list, quote and footnote boundaries follow `MarkdownParser.ets`. The column weighting and measured placeholders in `MarkdownTable.ets` and `MarkdownRenderer.ets` adapt `TableRender` and `LazyBlockGroup` from `markdown/src/main/ets/render/Blocks.ets`.

## Streamdown / remend

[remend 1.5.3](https://github.com/vercel/streamdown/tree/3cb4202e9ee92632a9b3e986fb8cfb0639403bd1/packages/remend), Copyright 2023 Vercel, Inc., is distributed under [Apache-2.0](LICENSE). The [upstream notice](chat-ui/src/main/resources/rawfile/third_party/Streamdown.LICENSE) is included in `chat-ui`.

`MarkdownPreview.ets` adapts the inline code, emphasis and text-only link handlers. The block-math preview adapts the closing-pair rules of `katex-handler.ts`. All provisional delimiters disappear when streaming ends.

`MarkdownExport.ets` adapts [Streamdown's tableDataToTSV and neutralizeSpreadsheetFormula](https://github.com/vercel/streamdown/blob/3cb4202e9ee92632a9b3e986fb8cfb0639403bd1/packages/streamdown/lib/table/utils.ts) to native table cells, after inline text resolution.

## github-slugger

`MarkdownOutline.ets` adapts [github-slugger](https://github.com/Flet/github-slugger/blob/3461c4350868329c8530904d170358bca1d31448/index.js) for per-message heading IDs. ArkGenie uses a Map for collision handling and the upstream generated character table in `HeadingCharacters.ets`. The [ISC notice](chat-ui/src/main/resources/rawfile/third_party/github-slugger.LICENSE) is included in `chat-ui`.

## lv-markdown-in

The [lv-markdown-in demo](https://gitcode.com/weixin_44640245/lv-markdown-in/tree/984dc3f55c749a5677d79f45ef0a04ae9b89a3fc/entry/src/main/ets) inspired the grouped examples, segmented controls and the separation of draft text from the applied preview in the card editor. The gallery uses HarmonyOS system symbols. `MarkdownActions` adapts `DemoFeedback.ets` for the system clipboard. `RichMarkdown` integrates the callbacks and inline builder patterns in `TableInteractionDemoPage`, `TablePreview`, `TextSelectionDemoPage` and `PluginDemoPage`. Copyright (C) 2023-present LiuWei. The [MIT license](chat-ui/src/main/resources/rawfile/third_party/lv-markdown-in-demo.LICENSE) is included in both modules.

The optional `rich-markdown` module uses [@luvi/lv-markdown-in](https://gitcode.com/weixin_44640245/lv-markdown-in/tree/e37db95ee9f1aefd86b633526288af60ce41ec89/markdown) from OHPM. The module includes the following notices, including those bundled with the renderer.

| Package | License |
| --- | --- |
| `@luvi/lv-markdown-in` 3.4.8 | [MIT](rich-markdown/src/main/resources/rawfile/third_party/lv-markdown-in.LICENSE) |
| htmlparser2 10.0.0 and its dependencies | [Bundled licenses](rich-markdown/src/main/resources/rawfile/third_party/htmlparser2.LICENSE) |
| Mermaid and its dependencies | [Bundled licenses](rich-markdown/src/main/resources/rawfile/third_party/mermaid.LICENSE) |
| `@cangjie-tpc/formula_hybrid` 1.3.0 | [MIT](rich-markdown/src/main/resources/rawfile/third_party/formula_hybrid.LICENSE) |
| `@cangjie-tpc/prism_hybrid` 1.2.6 | [Apache-2.0](rich-markdown/src/main/resources/rawfile/third_party/prism_hybrid.LICENSE) |

## A2UI

[A2UI v0.9](https://github.com/a2ui-project/a2ui/tree/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651), Copyright 2024 Google LLC, is licensed under [Apache-2.0](genui/src/main/resources/rawfile/third_party/A2UI.LICENSE).

- `genui` includes the unmodified [regex_subset.ts](https://github.com/a2ui-project/a2ui/blob/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/typescript/core/web_core/src/common/regex_subset.ts) analyzer. `A2uiChecks` uses it to check patterns before compilation and limits both pattern and input length as in the Basic catalog.
- `ComponentCatalog`, `A2uiLayout` and `A2uiRenderer` adapt the [grid](https://github.com/a2ui-project/a2ui/blob/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/typescript/renderers/lit/a2ui_explorer/src/custom-grid.ts) and [slider](https://github.com/a2ui-project/a2ui/blob/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/typescript/renderers/lit/a2ui_explorer/src/custom-slider.ts) in the Lit explorer to ArkUI. Hosts register these extensions explicitly. The grid uses its available width and the slider writes to a scoped binding.
- The [v0.9 interaction cases](https://github.com/a2ui-project/a2ui/tree/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/typescript/renderers/lit/a2ui_explorer/tests/v0_9) inform [the compatibility check](tests/README.md). The official fixtures are read from a separate checkout.

The opt-in 1.0 adapter uses the [Basic catalog](https://github.com/a2ui-project/a2ui/blob/93730e57acf2d653f9b572da1d2ed094840c03d7/catalogs/basic/v1/catalog.json) and [common types](https://github.com/a2ui-project/a2ui/blob/93730e57acf2d653f9b572da1d2ed094840c03d7/specification/v1_0/json/common_types.json) at revision `93730e57acf2d653f9b572da1d2ed094840c03d7` under the same license. `A2uiProfile` adapts the reserved key checks and recursive resolution from [data-context.ts](https://github.com/a2ui-project/a2ui/blob/93730e57acf2d653f9b572da1d2ed094840c03d7/typescript/core/web_core/src/resolution/data-context.ts) to synchronous local bindings. `A2uiChoiceField` ports the [ChoicePicker](https://github.com/a2ui-project/a2ui/blob/93730e57acf2d653f9b572da1d2ed094840c03d7/typescript/core/web_core/src/universal/basic_catalog/components/ChoicePicker.ts) label filter and choice presentation to ArkUI. `A2uiChecks` also reads path-bound [ValidationResult](https://github.com/a2ui-project/a2ui/blob/93730e57acf2d653f9b572da1d2ed094840c03d7/typescript/core/web_core/src/common/basic_functions.ts) objects. The verification scripts read the upstream examples in a separate checkout.

## AGenUI

[AGenUI](https://github.com/AGenUI/AGenUI/tree/66333730bdd934694caa99bc3c42fa0796438bf7) is licensed under [Apache-2.0](genui/src/main/resources/rawfile/third_party/AGenUI.LICENSE). The ArkTS implementation adapts the following algorithms from that revision.

| Upstream implementation | Adaptation in `genui` |
| --- | --- |
| `agenui_protocol_stream_extractor.cpp` | Incremental JSON framing in `A2uiStream`, with limits on size, depth and frame count |
| `agenui_edge_insets_parser.cpp` and `a2ui_unit_utils.h` | Bounded padding shorthand and HarmonyOS design-unit conversion in `A2uiV09` |
| `agenui_data_model.cpp` and `agenui_data_binding_data_value.cpp` | Root merging and relative template paths in `A2uiDataModel` and `A2uiBinding` |
| `agenui_data_value_parser.cpp` and `core/src/function_call/builtins/` | Pointer interpolation and local number, currency and plural formatting in `A2uiTextFormat` |
| `choicepicker_component_utils.h` | Single and multiple selection in `A2uiChoices` |
| [`modal_component.cpp`](https://github.com/AGenUI/AGenUI/blob/66333730bdd934694caa99bc3c42fa0796438bf7/platforms/harmony/agenui/src/main/cpp/a2ui/render/components/modal_component.cpp) | Trigger and content mounting, single-dialog guard and dismissal in `A2uiRenderer` and `A2uiRendererController`. ArkUI owns the cover and the host handles confirmation. |
| `audio_player_component_playback.cpp` and `video_component_playback.cpp` | Source changes, player state, progress and shutdown in `A2uiMedia` and `AudioTrack` |
| [`CustomChartComponent.ets`](https://github.com/AGenUI/AGenUI/blob/66333730bdd934694caa99bc3c42fa0796438bf7/playground/harmony/entry/src/main/ets/components/CustomChartComponent.ets) | `RideChart.ets` adapts the single-series bar, line and donut models, data sets and axis labels for a fixed route with a local data source. |

The upstream native SDK, its third-party binaries and its sample data are not redistributed. The optional [compatibility check](tests/README.md) reads a separate checkout.

## MPChart (demo only)

The demo uses [@ohos/mpchart 3.0.31](https://gitcode.com/openharmony-tpc/ohos_mpchart). See its [Apache-2.0 license](entry/src/main/resources/rawfile/third_party/mpchart.LICENSE) and [third-party notices](entry/src/main/resources/rawfile/third_party/mpchart.NOTICE), including MPAndroidChart. No ArkGenie library requires it.

## A2UIRender

- `A2uiAppearance.ets` adapts the width thresholds in [BreakpointUtils.ets](https://gitcode.com/GenerativeUI/A2UIRender/blob/9b0dac23886f8bbad41ef33c605ea422e26a18c4/genui/src/main/ets/core/common/BreakpointUtils.ets) to each card's measured width.

[A2UIRender](https://gitcode.com/GenerativeUI/A2UIRender), revision `4c1a9f8988797ec7b21a3f0f5a09d26217434745`, Copyright (c) 2026 Huawei Device Co., Ltd., is licensed under [Apache-2.0](genui/src/main/resources/rawfile/third_party/A2UIRender.LICENSE).

- `A2uiChecks` adapts `ChecksEngine` and built-in validators to bounded, locally evaluated ArkTS conditions. String lengths count Unicode code points.
- `ComponentCatalog` adapts the registration and wrapped builder lookup in [`CustomComponentFactory.ets`](https://gitcode.com/GenerativeUI/A2UIRender/blob/4c1a9f8988797ec7b21a3f0f5a09d26217434745/genui/src/main/ets/core/components/A2UI/CustomComponentFactory.ets). Builders are scoped to a host catalog and receive declared scalar properties for one row.
- `A2uiTextFormat` and `A2uiDateFormat` adapt `NativeFormatStringFunction` and `NativeFormatDateFunction` with a fixed set of formatters and per-row bindings.
- `A2uiDateTime` and the native date and time controls in `A2uiRenderer` adapt `CustomDateTimeInput`. The controls preserve wall time to the minute and check the range before writing.
- `A2uiClient` uses the catalog and instruction pattern from `CapabilitiesCore` and `promptBuilder`. It constructs events following the [A2UI v0.9 client message schema](https://github.com/a2ui-project/a2ui/blob/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/specification/v0_9/json/client_to_server.json). The reference examples and schema stay in a separate checkout.
- `A2uiMedia`, `A2uiPlayback` and `AudioTrack` adapt the ArkUI bindings and exclusive playback logic from [CustomAudioPlayer.ets](https://gitcode.com/GenerativeUI/A2UIRender/blob/9b0dac23886f8bbad41ef33c605ea422e26a18c4/genui/src/main/ets/core/components/A2UI/CustomAudioPlayer.ets) and [CustomVideo.ets](https://gitcode.com/GenerativeUI/A2UIRender/blob/9b0dac23886f8bbad41ef33c605ea422e26a18c4/genui/src/main/ets/core/components/A2UI/CustomVideo.ets) at revision `9b0dac23886f8bbad41ef33c605ea422e26a18c4` under the same license. The host controls source authorization. Audio and video share a per-view coordinator and release resources on dismissal or backgrounding.
