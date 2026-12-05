# Redesign proposal (not approved)

Goal: keep the life of the home screen (paper zines on a lavender desk, round white tools, Nunito and Courier Prime) and carry it into the other screens.

Mockup: `mockup.png` (source `mockup.html`). It is a sketch, not working code. Current screens: `../current-look/`.

## Problems seen in the current phone screens (390 x 844)

1. Home: New, the main action, looks the same as Delete.
2. Editor: the zine name and format are cut off; the panel scrolls and "Replace photo" sits at its bottom edge.
3. Export: the export action is below every sheet preview.
4. Contrast: light text on the lightest lavender is 3.0:1 to 3.4:1; WCAG 2.1 AA needs 4.5:1 for small text.

## Proposal

1. Home: a wide "New zine" button; Delete moves into More.
2. Editor: the page keeps the stage; thumbnails become small paper objects; tools split into Text, Photo and Paper tabs.
3. Export: sheets as a swipeable paper stack; paper size and Export PDF fixed at the bottom.
4. Desk gradient darkened (top colour `#85839f` to `#6a6884`) and small desk text uses `#f6f5fa` (4.9:1).

Not mocked: new zine, 3D preview, fold tutorial, desktop. Print output does not change.
