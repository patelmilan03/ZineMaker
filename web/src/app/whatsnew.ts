// "What's new": told once to people who already used the app, and always in the
// Menu. A first visit counts as up to date. The Android app has its own list
// (app/lib/data/services/whats_new.dart), because the two get different things.
//
// To announce something, add a release at the top with a new id. Leave it out
// when the change is not worth interrupting someone for.

export interface Release {
  id: string; // never changes once it is live: it is what a browser remembers
  date: string;
  items: Array<{ icon: string; title: string; text: string }>;
}

/** Newest first. */
export const RELEASES: readonly Release[] = [
  {
    id: '2026-12-mat',
    date: 'December 2026',
    items: [
      { icon: 'palette', title: 'A new look', text: 'Your zines now lie on a cutting mat. Choose from nine colour themes, day or night, in the Menu.' },
      { icon: 'pages', title: 'More ways to fold', text: 'Make an accordion, a single folio, or a mini-zine with a poster on the back.' },
      { icon: 'layout', title: 'Page styles', text: 'Put up to four photos on a page, or spread one across both facing pages.' },
      { icon: 'fold', title: 'A clearer fold guide', text: 'One fold at a time, with your own pages on the sheet.' },
      { icon: 'text', title: 'Cover titles you can read', text: 'Put the title on a label, or let it turn black or white to suit the photo.' },
    ],
  },
];

export const SEEN_KEY = 'whatsNewSeen';

/**
 * The releases someone has not been told about. [seen] is the newest id they
 * were shown; without one, or with one no longer listed, only the latest.
 */
export function unseenReleases(seen: string | null, all = RELEASES): readonly Release[] {
  const i = all.findIndex((r) => r.id === seen);
  return all.slice(0, i < 0 ? 1 : i);
}
