// Every night colour in the tokens reaches the web and the app. A slot only one
// look changes at night used to be dropped on Android (#237).
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const read = (path) => readFileSync(new URL(path, import.meta.url), 'utf8').replace(/\r\n/g, '\n');
const { desk } = JSON.parse(read('./tokens.json')).color;
const css = read('../../web/src/styles/tokens.css');
const dart = read('../../app/lib/ui/core/tokens_gen.dart');
const special = { 'action-2': 'action2', 'on-action-2': 'onAction2', 'text-2': 'text2', 'shadow-color': 'shadow' };
const camel = (s) => special[s] ?? s.replace(/-(\w)/g, (_, c) => c.toUpperCase());

for (const [id, look] of Object.entries(desk).filter(([k]) => !k.startsWith('$'))) {
  test(`night colours of ${id}`, () => {
    const at = id === 'mat' ? ':root[data-mode=night]' : `:root[data-theme=${id}][data-mode=night]`;
    const web = css.split(`${at} {`)[1].split('}')[0];
    const app = dart.split(`id: '${id}',`)[1].split('night: ZmMat(')[1].split('\n    )')[0];
    for (const [slot, { $value }] of Object.entries(look.night)) {
      assert.ok(web.includes(`--${slot}: ${$value};`), `web: ${slot}`);
      if (slot === 'action-hover') continue; // for the web's mouse pointer
      assert.ok(app.includes(`${camel(slot)}: Color(0xFF${$value.slice(1).toUpperCase()})`), `app: ${slot}`);
    }
  });
}
