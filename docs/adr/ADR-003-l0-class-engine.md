# ADR-003: Lesson 0 as a "class" lesson (LIO-48)

**Status:** proposed for review (Vera LIO-50, Sol LIO-51, CTO final review) · **Author:** Ada · **Date:** 2026-12-05
**Context:** The board approved a 9-step Lesson 0 (`l0-class-plan`, LIO-19) and its look (preview v6 screen 7, LIO-17). The CTO's decisions are in `l0-engineering-plan` rev 2 (LIO-46). Vera's approved tests (LIO-47, approved on LIO-52) fix the interfaces in `test/support/contract_l0.md`. L0 is not a series of tap-anywhere rounds like L1–L2. It uses side taps (right = next, left = back or nothing), counting anywhere, help timers, a celebration and a calendar.

## 1. A second engine for "class" lessons, still driven by data
- `assets/lessons/L0.json` has `"engine": "class"` and a list of steps. Each step has a `kind` (`music`, `color`, `shape`, `count`, `celebration`, `calendar`), what the left and right halves do (`off`, `next`, `back`, `nothing`), its voice key (`clip`), its music key (`music`) and its content (`color`, `shape`, `countTo`).
- `LessonRepository` lists and counts it like any lesson (`sessions: 2`, catalog order). It leaves its steps to `L0Lesson.load`. `SessionRunner` (L1–L2) is unchanged.
- `L0Lesson.load` checks the file. Unknown kinds or sides are errors. `back` may only lead to a color or shape step, so back can never re-enter a count, the celebration or the calendar. The right side never goes back.
- *Why:* new class lessons with these step kinds are new JSON files, not new code. L1–L2 keep working unchanged while they are on hold.
- *Rejected:* forcing L0 into `SessionRunner`'s beat script. Side taps, the 0.6 s guard and the calendar do not fit its "any tap goes forward" model, which the board replaced.

## 2. Logic apart from drawing
`L0ClassController` (in `lib/class/`) owns the class: the step on screen, side taps, counting, help, pause and completion. It runs on the injected `Clock` and on plain timers. `L0ClassScreen` only draws `controller.step` and forwards finger events. Teo's v6 screens can reuse the controller and the progress calls without the drawing.

## 3. Touch rules
- **Side taps** are judged when the finger lifts. It must be a *quick* tap: shorter than `kLongPressTimeout` (500 ms) and moved less than `kTouchSlop` (18 pt). The whole half of the screen is the target; the arrows only show which side works. A side tap less than **0.6 s** after the step started is ignored.
- **Count touches** are counted when the finger goes down, anywhere on the screen. While a number or the total is being said, touches are ignored, and there is never a 4th shape.
- Every touch on a tap step ends the help glow and starts the help timer again.

## 4. Sound
- `ClipOut` plays clips by key: voice from `assets/audio/<lang>/<key>.m4a`, music and sound from `assets/audio/sfx/<key>.m4a`. `JustAudioClipOut` has two players, voice and music. A new voice clip stops the one playing, so two voice lines can never overlap. Music may play under a voice line.
- A step's clips start **after the step's first frame**, so the child sees the step before hearing it. The tests' clip log also attributes each clip to the step on screen.
- Every step change stops all clips first. In debug builds `JustAudioClipOut.log` records every key played (the "clip-key logging").
- Clips: `music.open` on step 1. `col.red`, `shp.circle`, `cnt.n.1`–`3`, `tot.3`. One of `praise.01`–`08` on step 8, picked at random per class. `cal.today` with `music.close` underneath on step 9. **No `open.0x`**. No `sfx.celebration`, because the v6 spec says "no jingle".

## 5. Timings (from the approved plan, not style tokens)
Opening 2.5 s · celebration 3 s · sticker to home 2 s · total hold ≥ 1.5 s from the start of the total, then the shapes clear in 0.8 s · side-tap guard 0.6 s · help after 11 s for ages 1.5–3 (toddler band) and 8 s otherwise. On tap steps help is counted from the end of the step's line; on count steps it is counted from the step start or the last number. Help happens once per quiet spell: the line plays once more and the right edge glows (tap steps), or the next spot gets a sun halo (count steps). Help never moves the class on.

## 6. Progress (additions to `ProgressService`)
- `completeSession({stickerDay, steps})` saves the count, the event (`id, type, lessonId, at, sticker, steps`) and the start of the rest in **one** `ProgressStore.save`. So the class counts in the same write that places the sticker. Nothing is saved for the class before today is touched, and a class left earlier never counts.
- **Rest:** `restUntil()` returns null when Start is free. A class sets `restFrom` = now, and Start is free 1 hour later. If the clock is earlier than `restFrom` (it was set back), `restFrom` moves to now and is saved. Start is then never locked for more than 1 hour of clock time, also after a restart. `startSession()` itself does not enforce the rest: the home screen asks `restUntil()`.
- **Calendar day:** the local date when step 9 starts. `stickerDays()` gives the saved sticker days for the calendar.
- `reset()` clears lessons, events and the rest (back to L0).

## 7. Look
Built from v6 screen 7 and `handoff-spec-v6` "Lesson 0 class look". Colours, radii, shadows, brush widths, tap sizes and motion come from `lib/style/tokens.dart`, a copy of `liora-visual-style/tokens.css` (v2). Screen positions and sizes (lesson card, 170/130 count circles, 64/52 arrows, calendar tiles 72/42, today's 112 × 112 target) are in `L0Layout`, taken from the preview. Tablet sizes are used from a 600 pt shortest side up. The character, shapes, notes, rays and stickers are placeholder art drawn in code, with no new package, until Luz delivers the final art.

## 8. Temporary home
Teo's v6 child home is LIO-59. Until then `TempHome` is a plain, unstyled Start (a black triangle): it opens L0 while L0 is the current lesson, and the old `LessonScreen` after that. It does nothing while resting. Holding the top-left corner for 3 s opens the existing parent menu, so testers can use the hidden reset. Teo's home replaces it and uses the same calls: `currentLesson()`, `restUntil()`, `L0ClassScreen`.

## Open points
- The approved preview shows the 40 pt parent icon on class steps. It is left out of the L0 class here, because the gate (v6 screen 9) is not in this task. Mei/CTO to confirm when the gate is built.
- The preview shows a small ripple for an ignored extra touch during a count. It is not built yet (no test needs it); it can come with Luz's art.
