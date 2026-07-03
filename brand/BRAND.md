# IndexHood Brand Guidelines

**Thoughtful neo-brutalism.** Simple and clear to use. Professional, fun, trustworthy.

IndexHood handles people's money, so the interface never shouts or tricks. Neo-brutalism gives us honesty — visible borders, hard shadows, flat colors, no gradients or glass. "Thoughtful" means we use that boldness sparingly: generous whitespace, calm surfaces, and one green accent that always means *the index*.

## Logo

![IndexHood logo](logo.svg)

The mark is a **basket of asset tiles**: four tiles in a grid — the assets — with the green tile rising above the row, carrying an upward tick. One asset lifted by the rest: an index.

- Files: `logo.svg` (mark + wordmark), `logo-mark.svg` (mark only, favicons/avatars)
- Clear space: at least one tile-width on all sides
- Never: rotate, add gradients, drop the black outline, or recolor the green tile
- On dark backgrounds, keep the Paper-colored plate — the mark always sits on its own card

## Color

| Role | Name | Hex | Use |
|---|---|---|---|
| Primary | **Fern** | `#29CC6A` | The friendly green. Index values, primary buttons, gains, the brand tile |
| Primary-deep | Fern Ink | `#1FA659` | Hover/pressed green, green text on light surfaces |
| Ink | **Ink** | `#111111` | All borders, text, hard shadows |
| Surface | **Paper** | `#FAF7F0` | App background (warm, not sterile) |
| Card | White | `#FFFFFF` | Card faces |
| Accent | **Banana** | `#FFD23F` | Highlights, badges, ranked #1 |
| Accent | **Sky** | `#4D9DE0` | Links, informational chips |
| Alert | **Tomato** | `#FF5A5F` | Losses, destructive actions, errors |
| Muted | Stone | `#6B6B6B` | Secondary text |

Rules: Ink borders are `2px` minimum (`3px` for interactive elements). Gains are always Fern, losses always Tomato — never invert. Banana never carries meaning alone (decorative emphasis only).

## Shadow & shape

- Hard shadow, no blur: `box-shadow: 4px 4px 0 #111111` (cards), `6px 6px 0` (modals/hero)
- Interactive press: element translates `2px, 2px` and shadow shrinks to `2px 2px 0` — things physically *push in*
- Corner radius: `10px` cards, `8px` buttons/inputs, `999px` pills. Consistent, never mixed on one element
- No gradients, no blurs, no transparency on structural elements

## Typography

| Use | Face | Weight |
|---|---|---|
| Display / headings | **Space Grotesk** | 700 |
| Body / UI | **Inter** | 400 / 600 |
| Numbers, addresses, code | **IBM Plex Mono** | 500 |

All financial figures are set in IBM Plex Mono with tabular alignment. Headings are sentence case — we're confident, not loud.

## Voice

Plain, direct, a little warm. "Build your index." "Fees stay under 5%. Always." Never hype ("moon", "ape"), never fine-print-y. State bounds and risks in the same size type as everything else.

## CSS tokens

Canonical tokens live in [`tokens.css`](tokens.css) and are imported by the app and docs site.
