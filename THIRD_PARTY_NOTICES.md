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

`MarkdownInlineParser.ets` adapts the exact-run code span scanner, failed-backtick cache, content normalization and ASCII punctuation escapes. `StreamingMarkdownParser.ets` adapts fence marker, length, indentation and closing-tail checks. The native inline token model and basic emphasis/link handling are local code; the complete markdown-it parser, plugins and HTML renderer are not included. This remains a Markdown subset, with no HTML execution.

## jsonpointer

- Upstream: https://github.com/janl/node-jsonpointer/tree/v5.0.1
- Version: `5.0.1`, `jsonpointer.js`.
- Copyright (c) 2011-2015 Jan Lehnardt <jan@apache.org> & Marc Bachmann <https://github.com/marcbachmann>.
- License: MIT, included in [genui resources](genui/src/main/resources/rawfile/third_party/jsonpointer.LICENSE).

`JsonPointer.ets` adapts path compilation, tilde decoding, lookup and setter traversal to ArkTS. It adds strict escape/array-index checks, own-property-only reads, decoded reserved-segment rejection, and path/array limits. Surface updates apply the setter to a validated data copy. Data binding follows the path-based model described by [A2UI](https://github.com/a2ui-project/a2ui/blob/main/specification/v1_0/docs/a2ui_protocol.md); no A2UI renderer source is incorporated or full protocol compatibility claimed.
