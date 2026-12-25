# AmaaZine

**Turn your photos and words into a little magazine you can print, fold and hand to someone.**

**Live site: [zinemaker-3q0.pages.dev](https://zinemaker-3q0.pages.dev)** · [Android app](https://github.com/patelmilan03/ZineMaker/releases)

![The editor, open at a photo page and a text page](web/public/landing/step1.webp)

A zine is a small homemade magazine. The simplest one is a single sheet of paper that folds into eight pages with one cut. The hard part is the layout: half the pages have to print upside down, and all of them out of order, for the folded book to read correctly. AmaaZine works that out, so you only choose the photos and write the words.

It is free, with no account, no ads and nothing to buy.

## What it does

- **Page editor.** Add photos, crop, zoom and rotate them, and type directly on the page. Pages can hold one photo, two photos, text, or one photo spread across two facing pages.
- **3D preview.** Flip through the finished zine on screen before using any paper.
- **Print-ready export.** Save a PDF with every page already in the right place for printing, or a JPEG or PNG picture on the website.
- **Folding guide.** An animated 3D guide shows each fold and the one cut. On Android you can say "next" or press a volume button when your hands are full.
- **Flip video.** On Android, save or share a short video of the pages turning.
- **Colour themes.** Nine looks for the app, from a green cutting mat to dark and pastel.

| 3D preview | Folding guide |
|---|---|
| ![The 3D preview, with a page part way through a turn](web/public/landing/step2.webp) | ![The folding guide, with the printed sheet part way through a fold](web/public/landing/step3.webp) |

## Zine formats

| Format | What you get |
|---|---|
| Mini-zine | Eight pages from one sheet, with one cut and no staples |
| Single folio | Four pages from one sheet folded in half |
| Stapled booklet | 8, 12, 16 or 20 pages |
| Accordion | Eight panels in one long zigzag strip |
| Poster zine | A mini-zine that unfolds into a poster |

Paper sizes are A4, US Letter, A3 and A5. The website has every format. The Android app has the mini-zine and the booklets, and the newer formats will follow.

## Privacy

Zines and photos stay on your device, and the print files are made there too. The website counts visits anonymously, without cookies, and crash reports leave out your photos and words. The [privacy policy](https://zinemaker-3q0.pages.dev/privacy) has the details.

## How it is built

| Part | Built with |
|---|---|
| Website (`web/`) | TypeScript and Vite, with Canvas for drawing pages, pdf-lib for PDFs and three.js for 3D. Hosted on Cloudflare Pages |
| Android app (`app/`) | Flutter and Riverpod, with zines stored on the phone in SQLite |
| Shared (`shared/`) | Colour tokens and expected results used by both |

The website and the app are separate codebases that have to print the same zine. Both are tested against the same expected results for page order, photo placement and line breaks, so a layout that drifts on one side fails its tests.

## Status

AmaaZine is in active development by [Milan Patel](https://github.com/patelmilan03). The website is live, and the Android app is an early release that isn't on the Play Store yet.
