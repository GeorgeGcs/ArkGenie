// Run the pinned A2UI analyzer tests against the copy shipped in genui.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const { createHash } = require('node:crypto');
const { createLoader } = require('./helpers/ets-loader.cjs');

const root = process.argv[2];
if (!root) throw new Error('Usage: node tests/verify-regex.cjs <A2UI checkout>');
const revision = 'dcc9f1820f6daacb2b8cd78ef2aa630c7f517651';
const folder = 'typescript/core/web_core/src/common/';
const read = file => execFileSync('git', ['-C', root, 'show', revision + ':' + folder + file], { encoding: 'utf8' });
const source = 'genui/src/main/ets/model/regex_subset.ts';
assert.equal(fs.readFileSync(path.resolve(__dirname, '..', source), 'utf8').replace(/\r\n/g, '\n'),
  read('regex_subset.ts'), 'The bundled analyzer differs from the upstream source');
const test = read('regex_subset.test.ts');
assert.equal(createHash('sha256').update(test).digest('hex'),
  'c48389924f7ae27c60fb162adb0d8b96bc76b30f97b2d543c80c4d2e42ab8c7e', 'Unexpected upstream test source');
const load = createLoader();
const upstreamMocks = {
  'node:assert': { default: require('node:assert') },
  'node:test': require('node:test'),
  './regex_subset.js': load(source)
};
const ts = require('./helpers/ets-loader.cjs').getTypeScript();
const result = ts.transpileModule(test, {
  compilerOptions: { target: ts.ScriptTarget.ES2020, module: ts.ModuleKind.CommonJS }
});
new Function('require', 'exports', result.outputText)(name => {
  if (!Object.hasOwn(upstreamMocks, name)) throw new Error('Unexpected test import ' + name);
  return upstreamMocks[name];
}, {});
