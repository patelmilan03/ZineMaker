// Crash reporting (Sentry), off unless a DSN is set at build time.
//
// Sent: error type, a cleaned message, the stack trace, app version, screen
// (never the zine's id) and the browser's User-Agent. Never sent: photos, zine
// text, zine or file names, emails, cookies, clicks or typing. Sentry is told not to
// store the IP address. Nothing is sent on an ordinary visit, only on a crash.
//
// The rules here and in app/lib/platform/monitoring/monitoring.dart are the
// same, and the privacy page describes them: change all three together.
import * as Sentry from '@sentry/browser';

const MAX_MESSAGE = 200;

/**
 * An error message without anything a person wrote. Browsers quote the data that
 * failed (JSON.parse does), so whatever is in quotes goes, then paths and names.
 */
export function cleanMessage(raw: string): string {
  let s = raw;
  // A thrown value that is not an Error, or a query's parameters: could be anything.
  s = s.replace(/\b(with value|parameters|causing statement):[\s\S]*$/i, '$1: […]');
  // From the first opening quote to the last quote. An apostrophe inside a word is not one.
  s = s.replace(/(?<![\p{L}\p{N}])["'`“‘«][\s\S]*["'`”’»]/u, '[…]');
  s = s.replace(/(?<![\p{L}\p{N}])["'`“‘«][\s\S]*$/u, '[…]');
  s = s.split(/[\r\n]/, 1)[0]!;
  s = s.replace(/\b(data|blob|file|content|https?):\S+/gi, '[link]');
  s = s.replace(/\S+@\S+/g, '[email]');
  s = s.replace(/(?:[A-Za-z]:)?(?:[\\/][^\s\\/:]+){2,}/g, '[path]');
  s = s.replace(/\S+\.(jpe?g|png|gif|webp|heic|heif|avif|bmp|tiff?|svg|pdf|zip|json)\b/gi, '[file]');
  return s.trim().slice(0, MAX_MESSAGE);
}

/** A page or script address without its query, its fragment or a zine's id. */
export function cleanUrl(raw: string): string {
  if (/^(data|blob):/i.test(raw)) return '[link]';
  return raw.replace(/[?#].*$/s, '').replace(/\/zine\/[^/]+/, '/zine/:id');
}

/** Rebuild the event from the fields we allow; anything else an SDK update adds is dropped. */
export function scrubEvent(event: Sentry.ErrorEvent): Sentry.ErrorEvent {
  const out: Sentry.ErrorEvent = { type: undefined };
  if (event.event_id) out.event_id = event.event_id;
  if (event.timestamp) out.timestamp = event.timestamp;
  if (event.platform) out.platform = event.platform;
  if (event.level) out.level = event.level;
  if (event.release) out.release = event.release;
  if (event.environment) out.environment = event.environment;
  if (event.sdk) out.sdk = event.sdk;
  if (event.debug_meta) out.debug_meta = event.debug_meta;
  if (event.message) out.message = cleanMessage(event.message);
  if (event.exception?.values) {
    out.exception = {
      values: event.exception.values.map((ex) => ({
        type: ex.type && cleanMessage(ex.type),
        value: ex.value && cleanMessage(ex.value),
        mechanism: ex.mechanism && { type: ex.mechanism.type, handled: ex.mechanism.handled },
        stacktrace: ex.stacktrace && {
          frames: ex.stacktrace.frames?.map((f) => ({
            filename: f.filename && cleanUrl(f.filename),
            function: f.function,
            lineno: f.lineno,
            colno: f.colno,
            in_app: f.in_app,
          })),
        },
      })),
    };
  }
  const agent = event.request?.headers?.['User-Agent'];
  if (event.request) {
    out.request = {
      ...(event.request.url ? { url: cleanUrl(event.request.url) } : {}),
      ...(agent ? { headers: { 'User-Agent': agent } } : {}),
    };
  }
  return out;
}

export function monitoringOptions(dsn: string, release?: string, environment?: string): Sentry.BrowserOptions {
  return {
    dsn,
    release,
    environment,
    // The SDK collects all of these unless told not to. userInfo is also what
    // lets Sentry store the visitor's IP address.
    dataCollection: {
      userInfo: false,
      cookies: false,
      httpHeaders: { request: { allow: ['User-Agent'] }, response: false },
      httpBodies: [],
      urlQueryParams: false,
      graphQL: { document: false, variables: false },
      genAI: { inputs: false, outputs: false },
      mcp: { inputs: false, outputs: false },
      databaseQueryData: false,
      queues: false,
      stackFrameVariables: false,
      frameContextLines: 0,
    } satisfies Sentry.BrowserOptions['dataCollection'],
    // Named one by one, so there are no breadcrumbs, no console capture, no
    // locale or time zone, and no "session" sent on every visit.
    defaultIntegrations: false,
    integrations: [
      Sentry.eventFiltersIntegration(),
      Sentry.functionToStringIntegration(),
      Sentry.browserApiErrorsIntegration(),
      Sentry.globalHandlersIntegration(),
      Sentry.linkedErrorsIntegration(),
      Sentry.dedupeIntegration(),
      Sentry.httpContextIntegration(),
    ],
    maxBreadcrumbs: 0,
    sendClientReports: false,
    beforeSend: scrubEvent,
  };
}

export function initMonitoring(): void {
  // Vite replaces import.meta.env at build time; typed locally so the core tsconfig needs no vite types.
  const env = (import.meta as unknown as { env?: Record<string, string | undefined> }).env ?? {};
  if (!env.VITE_SENTRY_DSN) return;
  Sentry.init(monitoringOptions(env.VITE_SENTRY_DSN, env.VITE_APP_VERSION, env.MODE));
}
