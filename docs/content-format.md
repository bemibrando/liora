# Content files

Lessons, words and clips are data. A new lesson that uses existing step kinds needs no new code.

## `assets/lessons/catalog.json`
`{"lessons": ["L0", "L1", "L2"]}`. Lessons are played in this order, each for its `sessions` count (2). A listed lesson whose file is missing is skipped.

## Class lessons (`"engine": "class"`, e.g. `L0.json`)
```json
{ "id": "L0", "sessions": 2, "engine": "class",
  "steps": [ { "kind": "color", "color": "red", "clip": "col.red", "left": "nothing", "right": "next" }, … ] }
```
| Field | Values |
|---|---|
| `kind` | `music` (opening, moves on by itself), `color` (whole screen in a learning colour), `shape` (one shape on the lesson card), `count` (touch anywhere to `countTo`, then the total), `celebration`, `calendar` |
| `left`, `right` | what a quick tap on that half does: `off`, `next`, `back` (only to a color or shape step), `nothing`. The right side never goes back. |
| `clip` | the step's voice key (`col.red`, `shp.circle`, `cal.today`) |
| `music` | music key played when the step starts (`music.open`, `music.close`) |
| `color` | learning colour name (`red`, `blue`, `yellow`); a shape with no colour is drawn in L0's neutral colour |
| `shape` | `circle`, `square`, `triangle` |
| `countTo` | count steps only |

Counting says `cnt.n.<k>` for each touch and `tot.<countTo>` for the total. The celebration says one `praise.01`–`08`. Rules and timings: [ADR-003](adr/ADR-003-l0-class-engine.md).

## Session lessons (L1, L2)
`setup` slots and `do` steps compiled by `ScriptCompiler`; see [ADR-002](adr/ADR-002-l1-l2-implementation.md) and [test-contract.md](test-contract.md).

## Words and clips
| File | Content |
|---|---|
| `assets/i18n/<lang>/l0.json` | voice key → line, for `en`, `pt-BR`, `ja` (Noa owns the text) |
| `assets/i18n/<lang>/templates.json`, `lexicon.json`, `ui.json` | L1/L2 lines and the parent menu |
| `assets/audio/<lang>/<key>.m4a` | one voice clip per key per language |
| `assets/audio/sfx/<key>.m4a` | music and sound with no words, shared by all languages |

Clips are mono AAC 48 kbps `.m4a`. The current L0 clips are Ari's placeholders (LIO-54), converted from WAV with no trimming, so their lengths match Ari's table.
