// Crash reporting (Sentry), off unless a DSN is set at build time.
//
// What is sent: error type, message, stack trace, app version, browser. What is
// never sent: photos, zine text, emails, IP addresses, cookies, click/typing
// breadcrumbs. Photos and text stay on the device, so nothing here may attach them.
import * as Sentry from '@sentry/browser';

const DATA_URL = /data:[a-z]+\/[a-z0-9.+-]+;base64,[A-Za-z0-9+/=]{20,}/gi;

/** Strip anything that could carry user content or identity from an event. */
export function scrubEvent<T extends Sentry.ErrorEvent>(event: T): T {
  delete event.user;
  delete event.request?.cookies;
  delete event.request?.headers;
  delete event.request?.data;
  delete event.request?.query_string;
  event.breadcrumbs = undefined;
  const clean = (s?: string) => s?.replace(DATA_URL, '[image data removed]');
  event.message = clean(event.message);
  for (const ex of event.exception?.values ?? []) ex.value = clean(ex.value);
  return event;
}

export function initMonitoring(): void {
  // Vite replaces import.meta.env at build time; typed locally so the core tsconfig needs no vite types.
  const env = (import.meta as unknown as { env?: Record<string, string | undefined> }).env ?? {};
  const dsn = env.VITE_SENTRY_DSN;
  if (!dsn) return;
  Sentry.init({
    // No default PII: this SDK version sends none unless asked.
    dsn,
    release: env.VITE_APP_VERSION,
    environment: env.MODE,
    tracesSampleRate: 0,
    maxBreadcrumbs: 0,
    beforeBreadcrumb: () => null,
    beforeSend: scrubEvent,
  });
}
