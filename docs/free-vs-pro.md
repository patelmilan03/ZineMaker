# ZineMaker: Free vs Pro

2026-11-27 · @Milan

## Where we are now

Today the free tier makes a complete 8-page zine on A4 or US Letter. Pro adds length, more paper sizes, layout control and the finer background options. This is the split as built in the [ZineMaker demo](https://claude.ai/artifact/XtjQQmCga1v7kyukKQd15a), from the `TIERS` map in `config.js`.

| Feature | Tier | In the demo |
|---|---|---|
| Mini-zine (1 sheet, 8 pages, one cut, no staples) | Free | Built |
| Stapled booklet, 8 pages | Free | Built |
| Stapled booklet, 12 / 16 / 20 pages | Pro | Built |
| A4 and US Letter paper | Free | Built |
| A3 and A5 paper | Pro | Built |
| Fixed layout: photo left, text right | Free | Built |
| Swap photo and text sides | Free | Built; the demo still gates it as Pro |
| Change layout, custom layout | Pro | Placeholder ("Coming soon") |
| Fill / Fit, zoom, rotate, straighten | Free | Built |
| Text page: caption, full page or blank | Free | Built |
| Square-grid background, fixed 5 mm light grey | Free | Built |
| Dot-grid background | Pro | Built |
| Grid spacing, ink colour, strength | Pro | Built |
| Grid or plain border around Fit photos | Free | Built |
| PDF export: 5 print-ready PDFs a month (Export shows how many are left); fold test sheet unlimited | Free | Built |
| Unlimited PDF exports | Pro | Built |
| Layouts: 4 (3 built-in + 1 custom, saved on the device only) | Free | Limit agreed 2026-12-02 |
| Text page font size: small, medium, large | Free | Built |
| 3D preview and 3D folding tutorial | Free | Built |

The demo's test switch is gone (D18): Pro is unlocked by a friend Pro key until payments arrive.

## Free today, planned Pro (record, 2026-12-21)

Everything in AmaaZine is free today (`isAllowed()` returns true for every key). These features are listed as `'pro'` in the tier map (`web/src/core/config.ts`, `app/lib/domain/core/config.dart`) so they can move behind Pro one day without a redesign. Nothing is locked and none is shown as Pro.

| Feature | Tier key | Status |
|---|---|---|
| Single folio (4-page sheet folded in half) | `format.folio` | Built on web |
| Accordion (8 panels, two sheets glued into a zigzag strip) | `format.accordion` | Built on web |
| Poster zine (cover photo as a poster on one side, mini-zine on the other) | `format.poster` | Built on web |
| Two photos on a page, side by side or stacked | `layout.twoPhotos` | Built on web |
| One photo across two facing pages | `layout.photoSpread` | Built on web |

## Brainstorm: what else could be free or Pro

Other tools already give a basic 8-page zine away, so Pro has to sell new things (formats, looks, layouts, print-shop output), not the basics. [Dirty Little Zine](https://hackernews-dynamic.seasondane.workers.dev/news/48611896) is free with no ads or sign-up, on A4 or US Letter, with contain or cover fit, a caption per panel and 300 DPI JPG or PDF export. [EZZINE](https://mwm.ai/apps/ezzine/6758923332) also pitches no accounts. [ZINECORE](https://apps.apple.com/tr/app/zinecore/id6763522374) charges for templates and sticker packs: Pro at $4.99 a month, or $2.99 per pack.

These are suggestions to react to. Rows already in the table above are left out unless the suggestion moves them.

| Area | Offering | Suggested tier | Why |
|---|---|---|---|
| Layouts | Swap photo and text sides | Free, agreed | Gating a mirror image of a free layout feels petty |
| Layouts | Full-bleed photo page, no margins | Free, agreed | Dirty Little Zine does it; your printed zine used it |
| Layouts | Two photos on one page | Free, agreed | Same: parity with what people already get free |
| Layouts | Caption placed on the photo | Free, agreed | Same; also frees the facing page for another photo |
| Layouts | Layout packs: 3–4 photo grids, collage, text-only spread | Pro, agreed, design first | Clear new value; the "Change layout" button already points here |
| Layouts | Custom layouts: move and resize slots | Pro, agreed, design first | Power feature; expensive to build, worth charging for |
| Formats | 16-page mini-zine (two sheets), accordion, poster zine | Pro, agreed, design first | New formats are the easiest upgrade to explain |
| Formats | Creep compensation for 16–20 page booklets | Pro, agreed | Only matters for the Pro lengths |
| Formats | Manual double-sided printing (fronts, flip, backs) | Free, agreed | Many home printers can't print both sides; booklets fail without it |
| Formats | Cover position: ZineMaker order or Dirty Little Zine order | Dropped: ZineMaker order only | A folding preference, not a feature |
| Photos | Black and white | Free, agreed | Saves colour ink; the classic photocopied look |
| Photos | Halftone, risograph duotone, grain looks | Pro, agreed, design first | Strong zine identity, cheap to build on the canvas |
| Type | Font pack: typewriter variants, marker, display | Pro, agreed, design first | Visible on every page; ZINECORE-style packs sell |
| Type | Text alignment and size nudge | Free, agreed | Basic control; frustrating to gate |
| Backgrounds | Lined, kraft and newsprint paper textures | Pro, agreed | Extends the grid-and-dots split already agreed |
| Decoration | Stickers, stamps, tape doodles | Not chosen; open | The model ZINECORE uses |
| Templates | Premium template library: curated, striking zine templates (layouts, backgrounds, type treatments) | Pro, agreed, design first | Milan's idea; designs brainstormed in Claude Design, then implemented |
| Export | "Made with ZineMaker" line on the back cover | Free, on by default, anyone can remove it (agreed) | Growth from every printed copy; must stay small and optional |
| Export | Pages as images for sharing online | Not chosen; open | Sharing brings people in |
| Export | Print-shop PDF: single pages, bleed, crop marks | Pro, agreed | For people sending zines to a printer or selling them |
| Library | Unlimited saved zines | Superseded: 3 zines per account free, more with Pro | Storage is on the device; a cap feels hostile with no account |
| Library | Backup file: export and import a zine | Free, agreed | Protects work when a browser clears its storage |
| Library | Sync across devices | Superseded: Google Drive backup (3 zines free, more with Pro) | Needs accounts and a server, against the no-backend promise |

## Decisions log

Every free or Pro change lands here as a row, newest first. Brainstorm rows marked "agreed" are logged here.

| Date | Change | Tier |
|---|---|---|
| 2026-12-05 | Free: the 3 samples plus 1 zine of your own, ever (New and Duplicate count; deleting never gives it back). Samples keep their layout. Replaces the 3-creation limit (D19) | Free |
| 2026-12-02 | Free exports cut from 20 to 5 print-ready PDFs a month; Export shows "N exports left this month" to free users (D6e amended) | Free |
| 2026-12-02 | Free layouts: 4 in total, 3 built-in plus 1 custom layout saved on the device only | Free |
| 2026-12-02 | Full-page text gets a size choice (small, medium, large); the default is smaller than before | Free |
| 2026-11-30 | Friend Pro keys: one-time keys Milan hands out, each unlocks Pro on 2 devices, entered from the menu (D18) | Pro |
| 2026-11-30 | Until accounts: 20 (now 5) print-ready PDFs a month counted per device; no sign-in and no zine limit yet (D18c) | Free |
| 2026-11-27 | Premium template library (idea, not scheduled): curated, striking zine templates; designs brainstormed in Claude Design and handed over by Milan to implement | Pro |
| 2026-11-27 | Free limit reduced from 5 to 3 zine creations per account; Drive backup for free users follows (3 zines) | Free |
| 2026-11-27 | Free: 5 zine creations per Google account, for life (New, Duplicate and import count; samples and Drive restores don't; deleting never gives a creation back). Zines beyond the limit can be edited but 3D preview, PDF export, fold test sheet and Drive backup stay locked until Pro (reverses "Unlimited saved zines"; limit since reduced to 3) | Free |
| 2026-11-27 | More than the free zine limit (now 3) | Pro |
| 2026-11-27 | 20 print-ready PDF exports per calendar month (new builds only; Save again and the fold test sheet don't count); shows the reset date at the limit | Free |
| 2026-11-27 | Unlimited PDF exports | Pro |
| 2026-11-27 | Re-filling and re-exporting one of the free zines is allowed (since limited by the monthly export quota) | Free |
| 2026-11-27 | Drive backup is a folder per zine (zine.json + original photos), not one file; the manual backup file stays one `.zine` file | All |
| 2026-11-27 | Pro sold in the app too: a buy button paid through Google Play Billing, via RevenueCat (reverses "never Google Play payments") | Pro |
| 2026-11-27 | Payments through RevenueCat, never Google Play payments: Pro sold on the website, the app only unlocks it (since replaced: the app sells Pro too) | Pro |
| 2026-11-27 | Full-page ad after each export, skippable after 5 seconds, then the PDF save prompt | Free |
| 2026-11-27 | On phones, the ad strip sits below the editor's page strip | Free |
| 2026-11-27 | Ads are personalised only with consent; anyone who declines gets non-personalised ads | Free |
| 2026-11-27 | Ads for free users: a strip at the bottom of every screen, plus one full-page ad after each export | Free |
| 2026-11-27 | No ads, permanently | Pro |
| 2026-11-27 | Google Drive backup of up to 5 zines (since replaced: 3, matching the free zine limit) | Free |
| 2026-11-27 | Google Drive backup of more than 5 zines (now: more than 3) | Pro |
| 2026-11-27 | Drive backup is automatic, to a visible "ZineMaker" folder in the user's Drive | All |
| 2026-11-27 | Photos go only to the user's own Google Drive, never to ZineMaker's servers | All |
| 2026-11-27 | Google sign-in required for everyone (reverses "no account") | All |
| 2026-11-27 | Pro tied to the Google account, replacing the licence key | Pro |
| 2026-11-27 | In the Flutter app, Pro bought through the app store and linked to the account (since replaced: no Google Play payments) | Pro |
| 2026-11-27 | Undo and redo in the editor, in the first build | Free |
| 2026-11-27 | iPhone HEIC photos converted on the device | Free |
| 2026-11-27 | Analytics: cookieless website visit counts, anonymous in-app events, crash reports | All |
| 2026-11-27 | Fold test sheet gets a 5 cm check line | Free |
| 2026-11-27 | "ZineMaker" stays the working title; name checked before launch | All |
| 2026-11-27 | Mini-zine cover stays bottom right (ZineMaker order only, no setting) | Free |
| 2026-11-27 | Unlimited saved zines (since replaced: 3 zines per account for free, more with Pro) | Free |
| 2026-11-27 | Paper textures: lined, kraft, newsprint | Pro |
| 2026-11-27 | Creep compensation for 16–20 page booklets | Pro |
| 2026-11-27 | Print-shop PDF: single pages, bleed, crop marks | Pro |
| 2026-11-27 | Text alignment and size nudge | Free |
| 2026-11-27 | Black-and-white photos | Free |
| 2026-11-27 | Backup file: export and import a zine | Free |
| 2026-11-27 | Manual double-sided printing | Free |
| 2026-11-27 | Full-bleed photos bleed only into folds and the cut; a small margin stays on sheet edges | Free |
| 2026-11-27 | Caption on the photo uses a small white label box | Free |
| 2026-11-27 | Two photos on one page: stacked, side by side, and big + small | Free |
| 2026-11-27 | Pro is a one-time unlock with a licence key; no account (since replaced by the Google account) | Pro |
| 2026-11-27 | "Made with ZineMaker" line on the back cover: on by default, anyone can remove it | Free |
| 2026-11-27 | Design first for Pro: layout packs and custom layouts, photo looks, font pack, new formats | Pro |
| 2026-11-27 | Caption placed on the photo | Free |
| 2026-11-27 | Two photos on one page | Free |
| 2026-11-27 | Full-bleed photo pages | Free |
| 2026-11-27 | Swap photo and text sides, moved from Pro | Free |
| 2026-11-27 | Grid or plain border around Fit photos | Free |
| 2026-11-27 | Grid spacing, ink colour and strength controls | Pro |
| 2026-11-27 | Dot-grid background | Pro |
| 2026-11-27 | Square-grid background, fixed 5 mm light grey | Free |
| 2026-11-27 | Starting split from the brief: mini-zine, 8-page booklet, A4 and US Letter, fixed photo-left layout, Fill / Fit, PDF export | Free |
| 2026-11-27 | Starting split from the brief: 12, 16 and 20 page booklets, A3 and A5, alternate and custom layouts | Pro |

## Specs for Claude Code

The demo stays as it is; these are what Claude Code builds next. Free layouts first, then the four Pro areas to design. Measurements come from the Dirty Little Zine PDF you printed.

### Free: photo page layouts

Every photo page (and the cover photo) gets a layout picker. Each slot keeps Fill / Fit, zoom, rotate, straighten and its own low-resolution badge.

| Layout | Slots | How it sits |
|---|---|---|
| Single, with margins | 1 | Today's layout |
| Single, full bleed | 1 | Photo runs to the page edge at folds and the cut; a ~4 mm margin stays on any edge that is the sheet's outer edge |
| Two, stacked | 2 | Equal halves, top and bottom, ~5 mm gap, ~2.5 mm sides, ~4 mm top and bottom |
| Two, side by side | 2 | Two portrait slots, ~4 mm gap |
| Big + small | 2 | Two-thirds and one-third, stacked |

- **Which edges bleed** comes from the imposition: each page's edges are tagged fold, cut or sheet edge. On a mini-zine every page has at least one sheet edge. On booklets only the spine is a fold, so full bleed mostly matters for mini-zines.
- **Caption on the photo:** optional per slot, a small white label box inside the photo near its bottom edge, Courier Prime at about 7–8 pt, up to ~40 characters (a constant, like the other text limits).
- **Swap photo and text sides:** free; change `layout.swap` to `free` in the tier map.
- **Credit line:** "Made with ZineMaker" at about 6 pt, bottom centre of the back cover. A switch on the Export screen, on by default for everyone, remembered per zine.

### Free: printing, text and library

- **Manual double-sided printing:** for printers that can't print both sides. Export offers "My printer can't print both sides": print the fronts, flip the stack as shown, print the backs. The fold test sheet gets a version for this so people can check the flip first.
- **Black-and-white photos:** a switch per photo, plus one for the whole zine. Converted when the page is drawn, so the original stays in colour.
- **Text alignment and size nudge:** left, centre or right per text page, and a size step up or down. Auto-shrink still wins: typing stops when the page is full.
- **Backup file:** export a zine as one file holding its pages and original photos; import it on any device. Restoring adds a copy rather than overwriting.
- **Zine limit (replaces "unlimited saved zines"):** a free account can create 3 zines in its lifetime; zines beyond that can be edited but not previewed in 3D, exported or backed up until Pro. See `decisions.md` D5-T3.
- **Cover position:** the mini-zine cover stays bottom right, as in the 3D tutorial. No setting.

### Pro: design first

1. **Layout packs and custom layouts.** Packs: 3–4 photo grids, a collage with slight rotations, a text-only spread, one photo across two facing pages (split into halves on the sheet). Custom: move and resize slots on a snapping grid, save as a reusable layout. Open: how many layouts the first pack holds, and whether text pages get layouts too.
2. **Photo looks.** Photocopy (high-contrast threshold), halftone (adjustable dot size), risograph duotone (two inks, slight misregistration), grain. Rendered on the canvas at export resolution. Open: per photo or one look for the whole zine.
3. **Font pack.** 4–6 OFL-licensed fonts chosen for small print sizes: a second typewriter, a marker hand, a condensed display, a serif. Picked per zine for title and body.
4. **New formats.** 16-page mini-zine, accordion (concertina strip), poster zine (a poster on one side, pages on the other). Each needs its own imposition function, fold diagram and, later, a 3D folding tutorial. Open: which sheet layout the 16-page mini uses.
5. **Premium template library.** A curated set of striking zine templates (layouts, backgrounds, type treatments). Designs to be brainstormed in Claude Design; Milan hands over finished designs to implement. Not scheduled to a milestone yet.

### Pro: print and paper

- **Print-shop PDF:** one page per PDF page in reading order, 3 mm bleed and crop marks, for sending to a printer or selling copies. Full-bleed photos extend into the bleed.
- **Creep compensation:** on 16–20 page booklets, inner pages' content shifts towards the spine by a small amount per sheet, so the trimmed edge lines up. Paper thickness is a setting with a sensible default.
- **Paper textures:** lined, kraft and newsprint, using the same zine default and per-page override as the grid and dot backgrounds.

## Accounts: Google sign-in

Everyone signs in with Google before making a zine. The account carries Pro to every device and backs zines up to the user's own Google Drive; photos never reach ZineMaker's servers.

- **What sign-in adds:** Pro on every device, website and app; automatic Drive backup.
- **Where photos go:** the device and the user's own Google Drive only. The privacy line changes from "Nothing is uploaded" to something like "We never see your photos: they stay on your device and in your own Google Drive."
- **Drive backup:** automatic shortly after each edit, into a visible "ZineMaker" folder the user can open and delete. One backup per zine, in the same format as the free backup file (pages plus original photos). Free covers 3 zines (its whole free limit); Pro backs up all of them.
- **Drive permission:** ask only for files ZineMaker creates, not the whole Drive.
- **Settled:** a free account has at most 3 unlocked zines, and zines beyond the 3rd aren't backed up (see `decisions.md` D5-T3). Drive backups are a folder per zine (D5-P2).

| Earlier decision | Now |
|---|---|
| No account, no login | Google sign-in required for everyone |
| Pro remembered by a licence key | Pro tied to the Google account |
| "Nothing is uploaded" | Photos may go to the user's own Drive; never to ZineMaker |
| No backend | Google for sign-in and Drive, RevenueCat for purchases and Pro status; whether an own server is needed is a Claude Code decision |

Trade-off: Dirty Little Zine and EZZINE both pitch no sign-up, so required sign-in adds a step before someone's first zine.

## Ads in the free tier

Free users see a small ad strip at the bottom of every screen and one full-page ad after each export; Pro removes ads for good.

- **Bottom strip:** on every screen. In the phone editor it sits below the page strip, so the editing area gets about 50 px shorter.
- **After export:** one full-page ad, skippable after 5 seconds, then the PDF save prompt.
- **Personalised only with consent:** people are asked once. Anyone who says no gets non-personalised (contextual) ads. The consent pop-up is needed in the EU, the UK and other regions with similar rules.
- **Why not non-personalised only:** the revenue gap is large. In [Google's 2019 test](https://services.google.com/fh/files/misc/disabling_third-party_cookies_publisher_revenue.pdf), traffic shown only non-personalised ads earned 52% less on average (median 64% less) across the top 500 publishers. A [May 2026 PNAS study](https://www.eurekalert.org/news-releases/1128608) of 200 million impressions found removing third-party cookies cut revenue by about 35%, and about 66% in the EU.
- **Ads never see zine content:** the ad slot is separate from the editor; photos and text are never passed to the ad network.
- **Privacy page** must say which ads run, what consent covers and how to change it.
- The demo has no ads (its sandbox blocks ad networks); they come with the build in Claude Code.

## Pricing and unlocking Pro

Agreed: Pro is a one-time purchase tied to the user's Google account. It's sold on the website and in the app, and RevenueCat keeps one record of who has Pro. It unlocks everywhere they sign in and removes ads permanently.

| Where | How Pro is bought | How it comes back |
|---|---|---|
| Website | [RevenueCat Web Billing](https://revenuecat.com/docs/web/web-billing/configuring-overview) (card payments run on Stripe), while signed in with Google | Sign in on any device |
| Flutter app | A buy button in the app, paid through Google Play Billing via RevenueCat's SDK | Sign in with the same Google account |

**Fees, per sale.** Every cut below is a share of each Pro sale, not a setup charge. The only one-off cost is Google Play's $25 developer registration.

| Where Pro is bought | Cut per sale |
|---|---|
| Website | Stripe's card fee |
| App, India and most countries | Google 15% on the first $1M of earnings a year, after [enrolling in the 15% tier](https://support.google.com/googleplay/android-developer/answer/10632485) in Play Console (30% otherwise) |
| App, US, UK and EEA | Google [10% service fee plus 5% billing fee](https://support.google.com/googleplay/android-developer/answer/112622) on the first $1M a year |
| All sales, once tracked revenue passes $2,500 a month | [RevenueCat 1%](https://revenuecat.com/pricing) of all tracked revenue |

**What the app may say.** Because the app now sells Pro, it can't point people to the website to buy or mention a lower web price. Outside the app (the website, email, social posts) that's allowed.

**Check before building:**

- Pro bought on the website unlocking in the app. RevenueCat is built for this, but Google's [Payments FAQ](https://support.google.com/googleplay/android-developer/answer/10281818) only spells it out for apps that sell nothing; confirm in the Payments policy.
- If an iPhone app ships, Apple requires its own [in-app purchase](https://developer.apple.com/app-store/review/guidelines/) there too; RevenueCat supports it.
- Stripe takes new Indian businesses [by invite only](https://support.stripe.com/questions/stripe-accounts-are-invite-only-in-india). RevenueCat also works with Paddle as a backup.

Open: the price, pricing for India versus other countries, and whether the website and the app charge the same.

## Launch checklist

Actions to finish before launch, moved here from the revisit list. Tick them off as they're done.

- [ ] **Print test:** print the fold test sheet on A4 and US Letter, double-sided, on a couple of printers; the new 5 cm line should measure 5 cm.
- [ ] **Name check:** domain and trademarks for "ZineMaker" or whatever replaces it.
- [ ] **Privacy policy and terms:** needed for Google sign-in, Drive access, ads and payments.
- [ ] **Google sign-in setup:** including Google's app verification if the Drive permission needs it.
- [ ] **Ad consent pop-up:** set up for the regions that require it.
- [ ] **Demo video:** record the 3D folding animation.
- [ ] **How-to-print FAQ:** printer settings, double-sided printing, turning off "Fit to page".
- [ ] **Licence notices:** Nunito and Courier Prime (OFL), pdf-lib and three.js (MIT).

## Revisit later

All ten handoff items are settled: the decisions are in the log and the actions are in the launch checklist. Still open from the brainstorm:

- [ ] **Price.** The one-time Pro price, pricing for India versus other countries, and whether the website and the app charge the same.
- [ ] **Sticker and stamp packs.** Not chosen for Pro; keep, change or drop.
- [ ] **Pages as images.** Not chosen as free; pick a tier or drop it.
- [ ] **Ad network and consent tool.** Which ones; settle with the tech stack in Claude Code.
