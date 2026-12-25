// Anonymous counts (PostHog), off unless a project key is set at build time.
//
// Sent: which of the three events below happened, "web", and for an export the
// zine's format and the file type. Never sent: an id that lasts beyond the one
// event, zine names, words, photos, or the address of the page. Nothing is
// stored on the device: no cookies, no localStorage.
//
// A plain request instead of PostHog's own script, which would also record
// clicks, page addresses and the screen, and keep an id in a cookie.
//
// The rules here and in app/lib/platform/analytics/analytics.dart are the same,
// and the privacy page describes them: change all three together.
import type { FormatKey } from '../core/config.ts';

/** PostHog's EU servers. Also allowed in public/_headers. */
export const ANALYTICS_HOST = 'https://eu.i.posthog.com';

export type AnalyticsEvent =
  | { name: 'visit' }
  | { name: 'zine started' }
  | { name: 'zine exported'; format: FormatKey; file: 'pdf' | 'jpeg' | 'png' };

/** The whole request. Only named fields go in, so nothing else can slip through. */
export function analyticsBody(key: string, event: AnalyticsEvent): string {
  return JSON.stringify({
    api_key: key,
    event: event.name,
    distinct_id: crypto.randomUUID(), // PostHog needs one; new every time, so events can't be joined up
    properties: {
      platform: 'web',
      ...(event.name === 'zine exported' ? { format: event.format, file: event.file } : {}),
      $process_person_profile: false,
      $geoip_disable: true, // no location worked out from the IP address
    },
  });
}

/** Counts an event. Never throws and never waits: a lost count is fine. */
export function count(event: AnalyticsEvent): void {
  const key = import.meta.env?.VITE_POSTHOG_KEY as string | undefined;
  if (!key) return;
  try {
    void fetch(`${ANALYTICS_HOST}/i/v0/e/`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: analyticsBody(key, event),
      credentials: 'omit',
      keepalive: true, // still sent when the page closes right after
    }).catch(() => {});
  } catch {
    // counting must never get in the way
  }
}
