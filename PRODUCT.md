# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

Targets are Android and web, as equals. There is no iOS app yet.

## Users

Students, artists, hobbyists, gift makers: anyone who wants one tool that turns their own photos and short text into a printable photo book. They work on an Android phone or in a browser, then print, fold and staple at home.

## Product Purpose

Make a zine from your photos, preview it in 3D, export a print-ready PDF, print, fold, staple. Success is a printed zine whose pages are in the right order.

## Positioning

Photos become a print-ready PDF with the right page order, plus a 3D preview and a 3D folding tutorial. Photos never reach ZineMaker's servers.

## Operating Context

- Flow: home (the user's zines), new zine (format, paper, background), editor, 3D preview, export, fold tutorial or booklet steps.
- Formats: one-sheet mini-zine and stapled booklet, printed on home printers.
- Zines and photos are stored on the device. Free use needs no account.

## Capabilities and Constraints

- Free and Pro tiers; the split is recorded in `docs/free-vs-pro.md`. Pro is unlocked by a friend key or a Pro account.
- Print output is identical on web and Android (`docs/decisions.md`).
- Zine text is Courier Prime and only its characters can be printed.
- Planned or open (do not present as shipped): payments, price, ads, Google Drive backup.

## Brand Commitments

- "ZineMaker" is a working title.
- Nunito for the interface, Courier Prime inside the zine.
- The life and vibe of the home screen (zines as paper objects) must survive any redesign.

## Evidence on Hand

- Live web app: https://zinemaker-3q0.pages.dev
- Three sample zines (generated art), screenshots in `docs/design/current-look/`.
- No testimonials, user numbers or press. Do not invent any.

## Product Principles

1. The printed zine is the product: page order and print fidelity come first.
2. The user's photos stay with the user.
3. One tool from photos to folded zine, usable by a first-timer.
4. Web and Android behave and print the same.

## Accessibility & Inclusion

WCAG 2.1 AA.
