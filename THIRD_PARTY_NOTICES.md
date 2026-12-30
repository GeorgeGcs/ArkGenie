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

`MarkdownInlineParser.ets` adapts the exact-run code span scanner, failed-backtick cache, content normalization and ASCII punctuation escapes. The `CodeFence` scanner in `StreamingMarkdownParser.ets` adapts the marker run, indentation limit and closing-tail checks to keep their state across chunks. The native inline token model and basic emphasis/link handling are local code. The complete markdown-it parser, plugins and HTML renderer are not included. This remains a Markdown subset, with no HTML execution.

## jsonpointer

- Upstream: https://github.com/janl/node-jsonpointer/tree/v5.0.1
- Version: `5.0.1`, `jsonpointer.js`.
- Copyright (c) 2011-2015 Jan Lehnardt <jan@apache.org> & Marc Bachmann <https://github.com/marcbachmann>.
- License: MIT, included in [genui resources](genui/src/main/resources/rawfile/third_party/jsonpointer.LICENSE).

`JsonPointer.ets` adapts path compilation, tilde decoding, lookup and setter traversal to ArkTS. It adds strict escape/array-index checks, own-property-only reads, decoded reserved-segment rejection, and path/array limits. Surface updates apply the setter to a validated data copy. Data binding follows the path-based model described by [A2UI](https://github.com/a2ui-project/a2ui/blob/main/specification/v1_0/docs/a2ui_protocol.md); the supported subset is documented in the [component guide](docs/guide/a2ui.md).

## ArkMark

[ArkMark](https://gitcode.com/QZRuoCheng/ArkMark) by QZRuoCheng, revision `86f8f4560e47222a027d4810cdd48708d94f0d6d`, is licensed under [Apache-2.0](chat-ui/src/main/resources/rawfile/third_party/ArkMark.LICENSE).

`MarkdownTable.ets` adapts the cell splitting, alignment and task marker rules from `markdown/src/main/ets/parser/MarkdownParser.ets`. The native parser handles escaped separators and matching code spans, limits cell counts and rechecks incomplete table delimiters during streaming.

`StreamingMarkdownParser.ets` and `MarkdownInlineParser.ets` also adapt ArkMark's thematic break, heading suffix and strikethrough rules to streamed blocks and native spans.

## Streamdown / remend

[remend 1.5.3](https://github.com/vercel/streamdown/tree/3cb4202e9ee92632a9b3e986fb8cfb0639403bd1/packages/remend), Copyright 2023 Vercel, Inc., is distributed under [Apache-2.0](LICENSE). The [upstream notice](chat-ui/src/main/resources/rawfile/third_party/Streamdown.LICENSE) is included in `chat-ui`.

`MarkdownPreview.ets` adapts the inline code, emphasis and text-only link handlers. It limits completion to the active line, consults the existing block parser and restores the source when streaming ends.

## lv-markdown-in

The [lv-markdown-in demo](https://gitcode.com/weixin_44640245/lv-markdown-in/tree/984dc3f55c749a5677d79f45ef0a04ae9b89a3fc/entry/src/main/ets) inspired the grouped examples, segmented controls and the separation of draft text from the applied preview in the card editor. The gallery uses HarmonyOS system symbols.

The optional `rich-markdown` module uses the published [@luvi/lv-markdown-in](https://gitcode.com/weixin_44640245/lv-markdown-in) package, version `3.4.7`. The renderer and its dependencies are installed by OHPM. The following license files are included in the module.

| Package | License |
| --- | --- |
| `@luvi/lv-markdown-in` 3.4.7 | [MIT](rich-markdown/src/main/resources/rawfile/third_party/lv-markdown-in.LICENSE) |
| `@luvi/html2md` 1.0.3 | [MIT](rich-markdown/src/main/resources/rawfile/third_party/html2md.LICENSE) |
| `@cangjie-tpc/formula_hybrid` 1.3.0 | [MIT](rich-markdown/src/main/resources/rawfile/third_party/formula_hybrid.LICENSE) |
| `@cangjie-tpc/prism_hybrid` 1.2.6 | [Apache-2.0](rich-markdown/src/main/resources/rawfile/third_party/prism_hybrid.LICENSE) |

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

The upstream native SDK, its third-party binaries and its sample data are not redistributed. The optional [compatibility check](tests/README.md) reads a separate checkout.

## A2UIRender

[A2UIRender](https://gitcode.com/GenerativeUI/A2UIRender), revision `4c1a9f8988797ec7b21a3f0f5a09d26217434745`, Copyright (c) 2026 Huawei Device Co., Ltd., is licensed under [Apache-2.0](genui/src/main/resources/rawfile/third_party/A2UIRender.LICENSE).

- `A2uiChecks` adapts `ChecksEngine` and built-in validators to bounded, locally evaluated ArkTS conditions. String lengths count Unicode code points.
- `ComponentCatalog` adapts the registration and wrapped builder lookup in [`CustomComponentFactory.ets`](https://gitcode.com/GenerativeUI/A2UIRender/blob/4c1a9f8988797ec7b21a3f0f5a09d26217434745/genui/src/main/ets/core/components/A2UI/CustomComponentFactory.ets). Builders are scoped to a host catalog and receive declared scalar properties for one row.
- `A2uiTextFormat` and `A2uiDateFormat` adapt `NativeFormatStringFunction` and `NativeFormatDateFunction` with a fixed set of formatters and per-row bindings.
- `A2uiDateTime` and the native date and time controls in `A2uiRenderer` adapt `CustomDateTimeInput`. The controls preserve wall time to the minute and check the range before writing.
- `A2uiClient` uses the catalog and instruction pattern from `CapabilitiesCore` and `promptBuilder`. It constructs events following the [A2UI v0.9 client message schema](https://github.com/a2ui-project/a2ui/blob/dcc9f1820f6daacb2b8cd78ef2aa630c7f517651/specification/v0_9/json/client_to_server.json). The reference examples and schema stay in a separate checkout.
