---
name: ZineMaker
description: Make a printable zine from your photos, preview it in 3D, print and fold it.
colors:
  lavender: "#85839f"
  slate: "#67657f"
  deep-slate: "#4e4c64"
  on-desk: "#f6f5fa"
  on-desk-soft: "#e8e6f1"
  paper-white: "#f4f3f8"
  paper-shade: "#e9e7f0"
  paper-edge: "#dcd9e6"
  zine-paper: "#fbfaf6"
  ink: "#23222b"
  ink-soft: "#555368"
  rule: "#d2cfdd"
  indigo: "#4d47a8"
  warn: "#f2b84b"
  danger: "#c4443c"
  cut: "#c8553d"
typography:
  display:
    fontFamily: "Nunito, ui-rounded, system-ui, sans-serif"
    fontSize: "clamp(28px, 4.4vw, 38px)"
    fontWeight: 800
    lineHeight: 1.1
  title:
    fontFamily: "Nunito, ui-rounded, system-ui, sans-serif"
    fontSize: "20px"
    fontWeight: 800
    lineHeight: 1.2
  body:
    fontFamily: "Nunito, ui-rounded, system-ui, sans-serif"
    fontSize: "16px"
    lineHeight: 1.5
  label:
    fontFamily: "Nunito, ui-rounded, system-ui, sans-serif"
    fontSize: "13px"
    fontWeight: 700
  print:
    fontFamily: "Courier Prime, Courier New, monospace"
rounded:
  sm: "12px"
  md: "16px"
  lg: "22px"
  pill: "24px"
components:
  button-primary:
    backgroundColor: "{colors.ink}"
    textColor: "#ffffff"
    rounded: "{rounded.pill}"
    height: "48px"
    padding: "0 20px"
  fab:
    backgroundColor: "#f1f0f6"
    textColor: "{colors.ink}"
    size: "48px"
  panel:
    backgroundColor: "{colors.paper-white}"
    textColor: "{colors.ink}"
    rounded: "{rounded.lg}"
    padding: "14px 16px"
  field:
    backgroundColor: "#ffffff"
    textColor: "{colors.ink}"
    rounded: "14px"
    height: "48px"
---

# Design System: ZineMaker

Records the look as shipped (web `web/src/styles/app.css`, app `app/lib/ui/core/theme.dart`). Screenshots: `docs/design/current-look/`. A proposed, not yet approved, redesign is in `docs/design/redesign/`.

## Overview

**Creative North Star: "The Making Desk"**

Zines are paper objects lying on a lavender desk, with round white tools beside them. The interface is calm, tactile and quiet so the user's photos are the only loud colour.

**Key Characteristics:**
- Lavender-to-slate ground, near-white ink on it
- Light paper surfaces for controls
- Zines drawn as physical objects (spine, page edges, shadow)
- Soft, rounded controls

## Colors

### Primary
- **Ink** (`ink`): primary buttons, text on paper, selected states.
- **Indigo** (`indigo`): focus rings and links on light surfaces.

### Neutral
- **Lavender Slate** (`lavender`, `slate`, `deep-slate`): the desk, a radial gradient from the top left.
- **Paper White** (`paper-white`, `paper-shade`, `paper-edge`): panels, sheets, controls.
- **Zine Paper** (`zine-paper`): pages of the zine itself.

### Status
- **Warn** for low resolution, **Danger** for destructive actions, **Cut** for cut lines in diagrams.

### Known gap
Near-white text on `lavender` measures 3.4:1 (`on-desk`) and 3.0:1 (`on-desk-soft`), below WCAG 2.1 AA 4.5:1 for small text.

## Typography

Nunito (bundled) for the interface, mostly weights 700 and 800. Courier Prime for everything inside the zine and for its text fields.

**The Print Face Rule.** Courier Prime means "this prints". Do not use it for interface chrome.

## Layout

Phone: one column, actions at the bottom within thumb reach. At 960px and in short landscape: page strip, stage and panel side by side. Content columns stop at 760px.

## Elevation & Depth

Depth marks physical things. The deepest, softest shadows belong to zines and pages; round tool buttons (`0 6px 16px rgba(28,25,50,.32)`), panels, sheets and cards carry softer ones. Controls on the desk are translucent white with a hairline border and no shadow.

## Shapes

Circles for tools, pills for buttons and chips, 12-24px rounding for cards and panels. Zine covers have a square spine side and rounded fore-edge.

## Components

- **Round tool (fab):** 48px white circle, ink icon, label below on the home screen.
- **Desk button:** 44px translucent circle or pill.
- **Chip:** translucent when off, white with shadow when on; a lock icon marks Pro.
- **Panel and bottom sheet:** Paper White, 22-24px top corners.
- **Zine carousel:** the signature; 3D covers with the centre one upright.

## Do's and Don'ts

- **Do** let user photos be the strongest colour on screen.
- **Do** keep touch targets at 44px or more (48dp on Android).
- **Do** respect reduced motion.
- **Don't** add loud brand colour to the chrome.
- **Don't** change the page renderer's output when restyling the interface.
