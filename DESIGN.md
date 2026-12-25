---
name: AmaaZine
description: Make a printable zine from your photos, preview it in 3D, print and fold it. Playful, handmade, hard-shadow design.
colors:
  paper: "#F8F6F1"
  surface: "#FCFBF7"
  surface-raised: "#FFFFFF"
  surface-sunken: "#F3EEE4"
  border-subtle: "#E4DFD3"
  ink-950: "#13095D"
  ink-900: "#1B1464"
  ink-700: "#292572"
  lime-400: "#C8F031"
  lime-300: "#D6F852"
  lime-600: "#AFD505"
  lime-800: "#526600"
  pink-400: "#FF4FA3"
  pink-100: "#FFD9E4"
  pink-700: "#B7046C"
  tangerine-400: "#FF8A3D"
  tangerine-100: "#FFDBC9"
  tangerine-700: "#9A4600"
  grey-500: "#757962"
  red-100: "#FFDAD6"
  red-600: "#BA1A1A"
typography:
  headline-xl: { fontFamily: "Rubik", fontSize: "48px", fontWeight: 800, lineHeight: "52px", letterSpacing: "-2%" }
  headline-lg: { fontFamily: "Rubik", fontSize: "36px", fontWeight: 700, lineHeight: "42px", letterSpacing: "-1%" }
  headline-md: { fontFamily: "Rubik", fontSize: "24px", fontWeight: 700, lineHeight: "30px" }
  headline-sm: { fontFamily: "Rubik", fontSize: "20px", fontWeight: 600, lineHeight: "26px" }
  body-lg: { fontFamily: "Plus Jakarta Sans", fontSize: "18px", fontWeight: 500, lineHeight: "28px" }
  body-md: { fontFamily: "Plus Jakarta Sans", fontSize: "16px", fontWeight: 400, lineHeight: "24px" }
  body-sm: { fontFamily: "Plus Jakarta Sans", fontSize: "14px", fontWeight: 400, lineHeight: "20px" }
  label-lg: { fontFamily: "Plus Jakarta Sans", fontSize: "15px", fontWeight: 700, lineHeight: "20px", letterSpacing: "1%" }
  label-md: { fontFamily: "Plus Jakarta Sans", fontSize: "13px", fontWeight: 700, lineHeight: "16px", letterSpacing: "2%" }
  label-sm: { fontFamily: "Plus Jakarta Sans", fontSize: "11px", fontWeight: 700, lineHeight: "14px", letterSpacing: "4%" }
rounded:
  sm: "8px"
  md: "16px"
  pill: "9999px"
spacing:
  2xs: "2px"
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
  2xl: "32px"
  3xl: "48px"
  4xl: "64px"
components:
  button:
    backgroundColor: "{colors.lime-400}"
    textColor: "{colors.ink-900}"
    rounded: "{rounded.md}"
    height: "58px"
  input:
    backgroundColor: "{colors.surface-raised}"
    textColor: "{colors.ink-900}"
    rounded: "{rounded.md}"
  panel:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink-900}"
    rounded: "{rounded.md}"
---

# Design System: AmaaZine

**Source of truth: the Penpot file "amaazine"** (`https://design.penpot.app/?screen=workspace&team-id=abd6e11f-0a53-80b6-8009-2004cbd861b5&file-id=250bbed6-231d-8173-8009-2004d81b6732`). Design changes happen there first; code follows the file, never the other way round. This document is a snapshot of the locked design (2026-12-21) for agents working in the repo. If it disagrees with Penpot, Penpot wins and this file gets updated. It replaces the old lavender "Making Desk" look (ZineMaker, Nunito, lavender desk).

## The cutting mat (web and Android, 2026-12-23)

**The look of both apps, chosen by Milan from the prototype on issue #227. It replaces the rules further down and the front matter above, which describe the look before it.** In Penpot, page 17 "Cutting mat: Website as built" shows the site, page 16 "Cutting mat: Android, full app" the app, and the `cutting-mat-web*` token sets hold the nine mats.

- **Idea:** you make a zine on a cutting mat. Tools and pages lie on the mat; sheets of paper hold the controls.
- **Mat:** a grid every 40px with a stronger line every 200px. The default is cutting mat green `#0b4a3e`; the eight themes are eight other mats. The editor lies on its own, quieter mat so pages stand out.
- **Paper:** flat and square-cornered with a soft shadow. No thick outlines and no hard offset shadows.
- **Action:** one primary button per screen, with a folded corner. Everything else is an outline or an underlined link.
- **Lemon** (secondary) is for notes, the tour, a finished export and the focus ring on the mat. On paper the focus ring is blue.
- **Type:** Anek Latin, one variable family. Headings get their voice from weight 800 and the width axis. Nothing is smaller than 14px.
- **Day and night:** the device decides, and Menu can override it (`data-mode` on `<html>`). At night the mat is darker and panels, menus, forms and sheets are dark in every look, with a thin top line in `option-border`. Zine pages, covers and printed sheets stay white. Dark has dark panels by day too.
- **Colours** come from `color.desk` in `shared/tokens/tokens.json`. CI fails on a colour written by hand (`check-colours.mjs`) and on text that is hard to read in any mat, day or night (`check-contrast.mjs`).
- **Drawn pictures** are the exception: `web/src/art/art.js` (sample photos) and `web/src/desk/desk.js` (the 3D desk) hold their own colours.
- **Android** (page 16): a header on the mat, a sheet of paper that scrolls, and a bar with the main action. The editor is an open book with a drawer of tool tiles in four tabs (Photo, Text, Page, Zine); a tool with settings opens a tray in place of the tiles. Shared pieces are in `app/lib/ui/core/zm_widgets.dart`. Page 16 draws three looks; the app offers the website's nine.
- **Front page menu bar:** plain at the very top, away while reading on, back as a taped strip of torn tracing paper (`--zine-paper`, see-through) on the way up.
- **Motion:** springs for the shelf and the accordion, scroll for the front page's desk. Reduced motion gets still pictures or an instant change.

## In code

Colour and size values live in `shared/tokens/tokens.json`. Run `node shared/tokens/build.mjs` after editing it; it writes the web CSS variables and the Flutter colours. Both apps use `color.desk`; `color.theme` is the look before it. CI fails on a colour written by hand in a screen, and on stale generated files. Component names shared by Penpot, web and Flutter are in `shared/components.json`. `shared/tokens/penpot.json` is a snapshot of Penpot's tokens and component names: refresh it with `penpot-sync.mjs` after changing Penpot, and CI checks `tokens.json` and the component list against it. Spacing, radius, border, shadow and type are generated straight from it.

## Overview

**Creative North Star: "The handmade desk"**

Playful and handmade: an off-white paper sheet with a dot grid, thick ink outlines, hard offset shadows, washi tape and stickers. Colour is loud but confined to actions and accents; the user's photos stay the star.

## Non-negotiable rules

- Paper is off-white `#F8F6F1` with a 40px dot grid, 2px dots at 10% ink. **The same in every theme.** No lilac or other tinted backgrounds or surfaces.
- Ink `#1B1464`, **3px outline** on every card, button, input and tile.
- **Hard offset shadows only** (2, 4 or 6px, no blur).
- Pink `#FF4FA3` 4px shadow = focus. Pink is also the selection colour in the editor.
- Primary action lime `#C8F031`, secondary pink `#FF4FA3`, accent tangerine `#FF8A3D` (in the default theme).
- Buttons 58px tall, radius 16. Touch targets 44px minimum.
- Rubik for headlines, Plus Jakarta Sans for text.
- Never use colour alone for state.
- Never hard-code a theme colour in a screen: use the roles primary, secondary, accent, soft, mid, deep.
- Panels `#FCFBF7`; sunken and disabled `#F3EEE4`; quiet borders `#E4DFD3`.

## Tokens

Token sets in Penpot: primitives, semantic, spacing, radius, border, shadow, typography, plus one `theme-*` set per extra theme. Names: `color.*`, `space.*`, `radius.*`, `border.*`, `shadow.*`, `type.*`. Never use a value that is not a token. A machine-readable export of the older token set is in `/mnt/project-files/amaazine-tokens.json` (its lilac paper is superseded by the off-white paper above).

### Semantic colours (default theme, Loud lime)

| Role | Token | Value |
|---|---|---|
| Page paper + dot grid | `color.bg.paper` | `#F8F6F1` |
| Panels | `color.bg.surface` | `#FCFBF7` |
| Cards, inputs | `color.bg.surface-raised` | `#FFFFFF` |
| Disabled / Pro-locked fill | `color.bg.surface-sunken`, `color.state.disabled-bg` | `#F3EEE4` |
| Inverse surface | `color.bg.inverse` | `#292572` |
| Text, outlines | `color.text.primary`, `color.border.ink` | `#1B1464` |
| Secondary text | `color.text.secondary` | `#292572` |
| Accent text | `color.text.accent` | `#B7046C` |
| Disabled text and border | `color.text.disabled`, `color.border.disabled` | `#757962` |
| Quiet border | `color.border.subtle` | `#E4DFD3` |
| Error | `color.text.error` / bg | `#BA1A1A` / `#FFDAD6` |
| Primary CTA (lime), hover | `color.action.primary` | `#C8F031`, `#D6F852` |
| Secondary CTA (pink) | `color.action.secondary` | `#FF4FA3` |
| Accent (tangerine), tape | `color.accent.tangerine`, `color.accent.tape` | `#FF8A3D`, `#FFDBC9` |

### Typography

Rubik for display, Plus Jakarta Sans for text. Scale: headline-xl 48/52 (800), headline-lg 36/42 (700), headline-md 24/30 (700), headline-sm 20/26 (600), body-lg 18/28 (500), body-md 16/24, body-sm 14/20, label-lg 15/20 (700), label-md 13/16 (700), label-sm 11/14 (700, used for tags like COMING SOON). Zine page text keeps its own print fonts (the six zine fonts), separate from interface type.

### Spacing, radius, borders, shadows

- Spacing: 2, 4, 8, 12, 16, 24, 32, 48, 64.
- Radius: sm 8, md 16, pill 9999.
- Borders: ink 3px (components), thin 2px (dividers).
- Shadows (hard, ink colour, no blur): sm 2px, md 4px, lg 6px, focus 4px pink.

## Themes

Eight colourways, picked at onboarding and switchable in Menu > Theme. Only primary, secondary, accent and the ramp change; paper, dots, outline, text and hard shadows stay the same (Dark has its own dark paper).

Ramp roles per theme: **Soft** = selected and hover fill, **Mid** = pressed and quiet borders, **Deep** = text on paper.

| Theme | Primary | Secondary | Accent | Soft / Mid / Deep |
|---|---|---|---|---|
| Loud lime (default) | `#C8F031` | `#FF4FA3` | `#FF8A3D` | `#D4DE95` / `#BAC095` / `#3D4127` (`#636B2F` stronger mid, 5.3:1) |
| Bubblegum | `#FF4FA3` | `#C8F031` | `#FF8A3D` | `#FFB8DC` / `#FD3DB5` / `#8C1946` (mid not for text) |
| Tangerine | `#FF8A3D` | `#FF4FA3` | `#C8F031` | `#F5F5DC` / `#F4A460` / `#A0522D` (`#E35336` badges only) |
| Midnight ink | `#292572` | `#C8F031` | `#FF4FA3` | `#8686AC` / `#505081` / `#272757` (`#0F0E47` darkest) |
| Dark ("Charcoal desk") | `#C8F031` (hover `#D6F852`) | `#FF77B8` | `#2A2A2D` | paper `#121212`, surface `#1C1C1E`, raised `#2A2A2D`, divider `#3A3A3E`, text `#ECECEC`, text-2 `#A8A8AD`, outline `#7C7C83`, hard shadow `#000000`, text on action `#121212` |
| Minimal | `#1B1464` (hover `#292572`) | `#FFFFFF` | `#D81B7E` | surface `#FFFFFF`, text-2 `#474551`, disabled text `#8A8678`, locked bg `#EFECE4`, text on action `#F8F6F1`, shadow `#F8F6F1` |
| Pastel (Figma #82 "Peach skyline") | `#FFDBBB` | `#BADDFF` | `#BAFFF5` | ink and outline `#496580`, text on secondary `#2F4357` |
| Cotton candy skies (Figma #38) | `#B298E7` | `#F5B8D5` | `#B8E3E9` | pink soft `#F9BEDD`, ink `#1B1464` |

Ramps for the first four come from Figma's colour combinations page (Mossy hollow, Space berries, Burnt sienna, Blue eclipse). Penpot page 01 Foundations > Theme palettes and page 07 hold the colour sources and contrast checks; the Components page has a kit per theme.

## Components

Naming: `Name/Variant`, for example `Button/Primary/Default`. Variant properties: Kind, State, Style, Size, Icon, Type, Color. Layers: label, title, body, icon / name. Edit the Penpot main component so every instance follows. Missing piece? Add it to page 02 Components first.

Library (page 02): Button (primary, secondary, destructive, disabled), Input, Text field with counter, Select with style toggles, Slider row, Chip (including Chip/Pro locked), Feature Pill, Icon Tile (including Icon Tile/Disabled), Panel button, Zine Card, Page Thumbnail, Zine tab, Top Nav, Toast, Export dialog, Tape (washi), Sticker, Coming Soon Tag, Pro Locked Row, Cover tag, Editing tag, Photo film-strip, and the editor pieces (toolbar, spread dots, page tabs: Photo, Text, Page, Zine).

Interaction: press sinks the element to the 2px shadow and shifts the fill to the hover tone; focus adds the pink 4px shadow on inputs and tiles.

## Pro elements

Everything is free today, but Pro stays **visible and disabled, never hidden**. Use the Pro Locked Row, Chip/Pro locked or Icon Tile/Disabled, and put the **COMING SOON** tag on every disabled Pro element. Do not wire Pro elements to real actions until Pro ships. Disabled colours: fill `#F3EEE4`, border and text `#757962`. Future Pro list: single folio, accordion and poster formats, 2 images per page, mini spread (one photo across two pages), free-form layout.

## Motion

Standard ease (0.2, 0, 0, 1); enter ease-out (0, 0, 0, 1); exit (0.3, 0, 1, 1). Durations: instant 100, fast 150, base 250, slow 400, page 600, stagger step 60 ms.

| Motion | Time | Notes |
|---|---|---|
| Press | 100ms | sink to 2px shadow, hover tone |
| Hover / focus | 150ms | pink 4px focus shadow |
| Screen forward | 250ms ease-out | slides in from right; back slides out to right |
| Sheet / panel | 250ms ease-out | editor options slide up from the toolbar |
| Page turn (3D) | 400ms standard (editor leaf animation 0.8s `cubic-bezier(.45,.05,.25,1)`) | rotates around the spine, perspective 1800px |
| Hero entrance | 600ms ease-out | cards drop in with 60ms stagger, then tape settles |

Respect reduced motion: replace slides with 100ms dissolves and skip the page-turn.

## Screens and flow

Mobile boards are 390x844; Landing is 1440 wide. Flow "Make a zine" starts at Landing. Screens (page 03): Landing (web), Explore, Library, New zine, Editor, 3D preview, Export. **Explore** is the scrollable zine carousel home (demo and user zines). Web: everyone lands on the landing page first, which links to Explore. Android opens straight on Explore. Onboarding (page 07): Welcome, Press pass, two chat questions, Reveal, then the Menu theme picker.

## Editor tools on the web (2026-12-23, #236)

The web editor follows the desk site (`ZineMaker-desk-3d`). The bar holds the name, typed in place, the saved state, undo, redo, "3D preview" and "Export". The side panel has three tabs: Page, Background and Whole zine. Under Page, "On this page" lists the photo, words and boxes; the chosen one's tools follow, all together. On phones the last button in the tab row tucks the panel away.

Tools never move while you work (#252, #253). Anything that explains a tool sits behind a "?" beside its name and opens over the panel on hover, keyboard focus or tap. The panel always keeps room for its scrollbar.

A zine's format is chosen when it is made and only shown afterwards; a stapled booklet can still change its number of pages (#282).

"Page style" shows eight small pictures for an inner page: full page, framed, two stacked, side by side, big and small, four, one photo across both pages, and words (#212, #250).

The earlier floating toolbar and one-view-at-a-time panel stay as Menu > Editor tools > Floating toolbar. A new editing tool must be added to both.

## Editor: "Open book" (locked)

- Web layout (window wider than 760px): spread 760px wide, each page 380px (A5, 148:210). Page tools drawer 350px on the right, 24px gap.
- Floating toolbar, 1.25 x one page wide, two rows, draggable by a 34px dotted grip (pink on hover); double-click the grip to reset it above the book. Under the book: layout buttons, 9 spread dots, photo strip. Undo / Redo sit in the top bar beside 3D preview and Export (Export is lime).
- Spreads: the front cover alone, [2,3] ... [14,15], then the back cover alone, each at the size of an inside page (#251). The strip calls them "Cover" and "Back". This replaces the cover sheet that was shown at both ends.
- Selected page: 6px pink outline inside the page and a pink "Editing page N" tab; the other page dims slightly. Clicking text or a photo selects that page first. Photo drag moves it, scroll zooms. Text is typed directly on the page.
- Undo/redo snapshots pages and zine settings; quick slider drags merge into one step. Ctrl+Z, Ctrl+Shift+Z, Ctrl+Y.
- Phone (760px or narrower): still two pages side by side (needed for the two-page full-bleed photo layout). Spread = window width minus 24px. Turn back / Turn page buttons, spread scrubber ("Spread 3 of 9 - pages 4 and 5"), dots, swipe on the page margin. A sideways-scrolling action bar replaces the toolbar; page tools are a bottom sheet (collapsed 104px, open 42% of screen). Tabs: Photo, Text, Page, Zine, Photos. Tapping a page collapses the sheet; "Zoom in on page" shows the spread about 1.9x wide scrolled to the selected page. Top bar: back, title, undo, redo, Export, more (3D preview). The mobile layout may still be rethought for small screens.

## Adding or changing UI

1. Read the screen or component in Penpot. 2. Change the Penpot component or screen first. 3. Update the web app (`web/`) and the Flutter app (`app/lib/`) to match. 4. Cite the Penpot board name in the PR description. Never invent a style in code that is not in the file. New screen: duplicate the nearest one on page 03, keep 390x844, build only from components, link the flow (slide 250ms ease-out), then check: tokens only, Pro marked, 58px buttons, contrast ok.

## Do's and Don'ts

- **Do** keep paper, outline and hard shadows identical in every theme.
- **Do** let user photos be the strongest colour on screen.
- **Do** keep Pro visible but disabled with the Coming Soon tag.
- **Don't** use blurred shadows, lilac or tinted backgrounds, or colour alone for state.
- **Don't** hard-code a theme colour or invent a style that is not in Penpot.
- **Don't** change the page renderer's output when restyling the interface.
