// Usage statistics (PostHog), off unless a project key is set at build time.
//
// Sent: which of the events below happened and when, "web", a random id kept in
// this browser, for an export the zine's format and the file type, and for a
// screen its name from the list below. Never sent: zine names or ids, words,
// photos, the address of the page, or who is signed in.
//
// The id lets PostHog join one browser's events into funnels, paths and
// stickiness. It is made at random and says nothing about the person. "Allow
// usage statistics" under Privacy deletes it and stops everything here.
//
// A plain request instead of PostHog's own script, which would also record
// clicks, page addresses and the screen.
//
// The privacy page describes this: change both together. The Android app has its
// own setup, which sends more.
import type { FormatKey } from '../core/config.ts';
import type { Route } from './router.ts';

/** PostHog's US servers. Also allowed in public/_headers. */
export const ANALYTICS_HOST = 'https://us.i.posthog.com';

const ID_KEY = 'zm-stats-id';
const OFF_KEY = 'zm-stats-off';
const TOLD_KEY = 'zm-stats-told';

/** What the charts call each screen. Written out, so an address or a zine's id can't end up here. */
const SCREENS: Record<Route['name'], string> = {
  landing: 'front page',
  home: 'library',
  new: 'new zine',
  editor: 'editor',
  preview: 'preview',
  export: 'export',
};

export type AnalyticsEvent =
  | { name: 'visit' }
  | { name: 'screen'; screen: Route['name'] }
  | { name: 'zine started' }
  | { name: 'zine exported'; format: FormatKey; file: 'pdf' | 'jpeg' | 'png' };

const projectKey = (): string => (import.meta.env?.VITE_POSTHOG_KEY as string | undefined) ?? '';

/** Does this build send statistics at all? Without a key there is nothing to switch off. */
export const usageStatsAvailable = (): boolean => projectKey() !== '';

// Where the browser won't save, both last until the page closes.
let heldId: string | null = null;
let heldOff = false;
let heldTold = false;

/** On until the person turns it off. Read every time, so a change in another tab counts here too. */
export function usageStatsAllowed(): boolean {
  if (heldOff) return false;
  try {
    return localStorage.getItem(OFF_KEY) === null;
  } catch {
    return true;
  }
}

/** Saves the choice. Off also deletes the id, so turning it on again starts as a new browser. */
export function setUsageStatsAllowed(on: boolean): void {
  heldOff = !on;
  heldId = null;
  try {
    if (on) localStorage.removeItem(OFF_KEY);
    else {
      localStorage.removeItem(ID_KEY);
      localStorage.setItem(OFF_KEY, '1');
      heldOff = false; // saved, so the saved choice decides from here, in every tab
    }
  } catch {
    // not saved; applies until the page closes
  }
}

/** Should the first-visit notice still show? Not once it is answered, or once statistics are off. */
export function usageStatsUntold(): boolean {
  if (!usageStatsAvailable() || !usageStatsAllowed() || heldTold) return false;
  try {
    return localStorage.getItem(TOLD_KEY) === null;
  } catch {
    return true;
  }
}

/** The person has answered the notice, or found the switch without it. */
export function setUsageStatsTold(): void {
  heldTold = true;
  try {
    localStorage.setItem(TOLD_KEY, '1');
  } catch {
    // not saved; applies until the page closes
  }
}

function browserId(): string {
  try {
    const saved = localStorage.getItem(ID_KEY);
    if (saved) return saved;
    const id = heldId ?? crypto.randomUUID();
    heldId = id;
    localStorage.setItem(ID_KEY, id);
    heldId = null;
    return id;
  } catch {
    return (heldId ??= crypto.randomUUID());
  }
}

/** The whole request. Only named fields go in, so nothing else can slip through. */
export function analyticsBody(key: string, event: AnalyticsEvent, id: string, at = new Date()): string {
  return JSON.stringify({
    api_key: key,
    event: event.name === 'screen' ? '$screen' : event.name, // PostHog's own name, which its paths chart knows
    distinct_id: id,
    timestamp: at.toISOString(), // two requests can arrive in the wrong order
    properties: {
      platform: 'web',
      ...(event.name === 'screen' ? { $screen_name: SCREENS[event.screen] } : {}),
      ...(event.name === 'zine exported' ? { format: event.format, file: event.file } : {}),
      $process_person_profile: false,
      $geoip_disable: true, // no location worked out from the IP address
    },
  });
}

/** Counts an event. Never throws and never waits: a lost count is fine. */
export function count(event: AnalyticsEvent): void {
  const key = projectKey();
  if (!key || !usageStatsAllowed()) return;
  try {
    void fetch(`${ANALYTICS_HOST}/i/v0/e/`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: analyticsBody(key, event, browserId()),
      credentials: 'omit',
      keepalive: true, // still sent when the page closes right after
    }).catch(() => {});
  } catch {
    // counting must never get in the way
  }
}
