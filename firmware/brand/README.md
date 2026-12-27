# Branding

Everything that makes the camera's web pages look like this product is in this folder. Change a file
here and every page follows on the next build: ours, Thingino's detailed pages and first setup.

| File | What it is |
|---|---|
| `NAME` | The product name, on one line. Pages use it wherever they say `{{name}}`. |
| `TAGLINE` | One line under the wordmark at login and first setup. Pages say `{{tagline}}`. |
| `wordmark.svg` | Shown at the top left of every page, 24 px high, and larger at login. Keep it under about 200 px wide at 24 px. `make_osd.py` also draws the logo for the video from it, white with a dark edge. |
| `icon.svg` | The icon on the browser tab. Square. |
| `colors.css` | All colours, for light and dark. Nothing else in the pages sets a colour. |

- The wordmark is an image, so it can't use the page's fonts: turn lettering into outlines, made of
  straight lines only (`M`, `L`, `Z`), which the logo for the video needs.
- It sits on `--ground`, which is light or dark with the device. An SVG can carry its own
  `@media (prefers-color-scheme: dark)` rule, as this one does.
- Keep text and background at least 4.5 to 1 in contrast: `--ink`, `--soft`, `--accent` and `--bad`
  on `--panel` and on `--ground`; `--on-accent` on `--accent`; `--on-bad` on `--bad`.
