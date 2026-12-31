// TypeScript checks for non-UI logic. This does not replace ArkTS/DevEco compilation.
const fs = require('node:fs');
const path = require('node:path');
const { getTypeScript } = require('./helpers/ets-loader.cjs');
const ts = getTypeScript();
const root = path.resolve(__dirname, '..');
const definitions = path.join(root, 'tests', '__platform_types__.d.ts');
// Only the signatures used by this adapter, checked against the platform SDK.
const platform = `
interface Resource { id: number; type: number; }
interface WrappedBuilder<T extends Object[]> { builder: (...args: T) => void; }
declare module '@arkgenie/genui' {
  export type ComponentCatalog = import('../genui/src/main/ets/model/A2uiMessage').ComponentCatalog;
  export type A2uiAction = import('../genui/src/main/ets/model/A2uiMessage').A2uiAction;
  export type A2uiClientMessage = import('../genui/src/main/ets/A2uiClient').A2uiClientMessage;
  export const BASIC_V1: string;
  export const A2uiActionType: typeof import('../genui/src/main/ets/model/A2uiMessage').A2uiActionType;
  export const A2uiClient: typeof import('../genui/src/main/ets/A2uiClient').A2uiClient;
  export const A2uiParser: typeof import('../genui/src/main/ets/model/A2uiMessage').A2uiParser;
  export const A2uiOp: typeof import('../genui/src/main/ets/model/A2uiMessage').A2uiOp;
  export type A2uiRendererController = import('../genui/src/main/ets/A2uiRendererController').A2uiRendererController;
  export const A2uiRendererController: typeof import('../genui/src/main/ets/A2uiRendererController').A2uiRendererController;
  export type A2uiStream = import('../genui/src/main/ets/model/A2uiStream').A2uiStream;
  export const A2uiStream: typeof import('../genui/src/main/ets/model/A2uiStream').A2uiStream;
  export type A2uiCardStream = import('../genui/src/main/ets/A2uiCardStream').A2uiCardStream;
  export const A2uiCardStream: typeof import('../genui/src/main/ets/A2uiCardStream').A2uiCardStream;
}
declare module '@arkgenie/core' {
  export type ChatRequest = import('../core/src/main/ets/transport/ChatTransport').ChatRequest;
}
declare module '@kit.AbilityKit' { export namespace common { interface Context {} } }
declare module '@kit.ArkData' {
  import { common } from '@kit.AbilityKit';
  export namespace preferences {
    type ValueType = string | number | boolean;
    interface Preferences {
      getSync(key: string, fallback: ValueType): ValueType;
      putSync(key: string, value: ValueType): void;
      flush(): Promise<void>;
    }
    function getPreferences(context: common.Context, options: { name: string }): Promise<Preferences>;
  }
}
`;
const options = { noEmit: true, strict: true, target: ts.ScriptTarget.ES2020,
  module: ts.ModuleKind.CommonJS, skipLibCheck: true };
const host = ts.createCompilerHost(options);
const nativeRead = host.readFile.bind(host);
function read(file) {
  if (path.resolve(file) === definitions) return platform;
  const original = file.endsWith('.ts') ? file.slice(0, -3) + '.ets' : '';
  if (original && fs.existsSync(original)) {
    return fs.readFileSync(original, 'utf8').replace(/@ObservedV2\s*/g, '').replace(/@Trace\s*/g, '').replace(/@Computed\s*/g, '');
  }
  return nativeRead(file);
}
host.readFile = read;
const nativeExists = host.fileExists.bind(host);
host.fileExists = file => path.resolve(file) === definitions || nativeExists(file) ||
  (file.endsWith('.ts') && fs.existsSync(file.slice(0, -3) + '.ets'));
host.getSourceFile = (file, languageVersion) => {
  const source = read(file);
  return source === undefined ? undefined : ts.createSourceFile(file, source, languageVersion, true);
};
const entries = ['core/src/main/ets/ChatController.ts',
  'core/src/main/ets/session/PreferencesSessionStore.ts',
  'core/src/main/ets/transport/SseParser.ts',
  'genui/src/main/ets/A2uiRendererController.ts',
  'genui/src/main/ets/A2uiClient.ts',
  'entry/src/main/ets/config/DemoReplies.ts',
  'entry/src/main/ets/config/CardPreview.ts',
  'entry/src/main/ets/config/RideSession.ts',
  'entry/src/main/ets/config/RideMessage.ts',
  'genui/src/main/ets/model/A2uiStream.ts',
  'genui/src/main/ets/model/A2uiPlayback.ts',
  'chat-ui/src/main/ets/components/ChatContentParser.ts',
  'core/src/main/ets/transport/MockTransport.ts',
  'chat-ui/src/main/ets/components/StreamingMarkdownParser.ts',
  'chat-ui/src/main/ets/components/MarkdownPreview.ts',
  'chat-ui/src/main/ets/components/MarkdownDocument.ts',
  'chat-ui/src/main/ets/components/MarkdownExport.ts',
  'chat-ui/src/main/ets/components/MarkdownRuns.ts',
  'rich-markdown/src/main/ets/MarkdownRenderState.ts',
  'chat-ui/src/main/ets/components/MarkdownInlineParser.ts',
  'chat-ui/src/main/ets/components/ComposerSubmission.ts'].map(file => path.join(root, file));
const program = ts.createProgram([...entries, definitions], options, host);
const diagnostics = ts.getPreEmitDiagnostics(program);
if (diagnostics.length) {
  console.error(ts.formatDiagnosticsWithColorAndContext(diagnostics, {
    getCanonicalFileName: f => f, getCurrentDirectory: () => root, getNewLine: () => '\n'
  }));
  process.exitCode = 1;
} else console.log('Core TypeScript logic checks passed (platform signatures stubbed; ArkTS compilation excluded).');
