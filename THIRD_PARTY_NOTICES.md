# Third-party notices

## eventsource-parser

- Upstream: https://github.com/rexxars/eventsource-parser
- Version: `v3.0.6`, `src/parse.ts`
- Source SHA-256: `65b6a2d59c455587c764e6bbfde4b1d1b5685cb395fe480004023990f06384bf`
- Copyright (c) 2025 Espen Hovlandsdal <espen@hovlandsdal.com>
- License: MIT. The full text is included in [core resources](core/src/main/resources/rawfile/third_party/eventsource-parser.LICENSE) and packaged with the library.

`core/src/main/ets/transport/SseParser.ets` adapts the upstream line splitting and event field processing to an ArkTS class. Changes include decoded Unicode BOM handling, buffer limits, EOF handling for a pending CR, and an optional legacy data-line mode. Unknown fields and invalid retry values are ignored. Event IDs describe individual parsed events; this API does not implement browser EventSource reconnection or Last-Event-ID persistence.
