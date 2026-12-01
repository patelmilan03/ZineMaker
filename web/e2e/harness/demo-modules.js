// Static imports of the frozen demo's modules (read only). Going through one
// static module graph guarantees pdf.js, images.js and the harness share the
// same storage.js instance.
export * as storage from '../../../zinemaker-handoff/app/js/storage.js';
export * as images from '../../../zinemaker-handoff/app/js/images.js';
export * as pdf from '../../../zinemaker-handoff/app/js/pdf.js';
export * as config from '../../../zinemaker-handoff/app/js/config.js';
