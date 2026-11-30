// The demo's DOM helpers, with the sheet's close reported to the app.
import { openSheet as demoOpenSheet } from './dom.demo.js';
import { post } from '../bridge.js';

export * from './dom.demo.js';

export function openSheet(opts) {
  return demoOpenSheet({
    ...opts,
    onClose: (r) => {
      opts.onClose?.(r);
      post({ type: 'close' });
    },
  });
}
