# L0 tests → acceptance criteria (LIO-47)

Sources: `l0-class-plan` and AC-L0-1 to AC-L0-9 (LIO-19), `l0-engineering-plan` rev 2 (LIO-46),
preview v6 screen 7 · Lesson 0 and `handoff-spec-v6` "Lesson 0 class look" (LIO-17),
`l0-language-status` (LIO-25). Interfaces: `test/support/contract_l0.md`.

| AC | What | Tests |
|---|---|---|
| AC-L0-1 | exactly 9 steps, in order, nothing inserted; L0 first in the catalog, 2 classes | `l0_lesson_test` (all), `l0_files_test` "lesson data" |
| AC-L0-2 | right = next (2, 3, 5, 6); left = nothing (2, 5) / back (3, 6); 0.6 s guard; drags and long presses ignored; back never into a count, the celebration or the calendar (20 quick left taps); side taps off on 1, 4, 7, 8, 9; clips never overlap | `l0_side_taps_test` (all) |
| AC-L0-3 | never joined: clip allowlist, exactly one praise, no `open.0x`; red only on 2, 5; no shape on 2, 5; no other learning color | `l0_never_joined_test`, `l0_files_test` "no open.0x" |
| AC-L0-4 | touch anywhere; touches ignored while a number is spoken; circles = last number; total, ~1.5 s, clear; no 4th circle; step 7 a new draw; 100-class layout check, circles 170/130 | `l0_counting_test` |
| AC-L0-5 | help on 2, 3, 5, 6 after ~8 s (10–12 s ages 1.5–3): line once + right-edge glow, never auto-advance; sun halo on the next count spot (4, 7); none on 1, 8, 9; counts per step index | `l0_help_test`, `l0_completion_test` "counted per step index" |
| AC-L0-6 | no timers, scores, text to read (only day numbers on step 9) or failure language | `l0_screen_test` "no text", "no timer, score…", `l0_files_test` "no failure language" |
| AC-L0-7 | the class counts in the same write that places the sticker; a kill before restarts at step 1; 2 classes move on; 1 hour rest (not 2); clock set back locks Start ≤ 1 hour; sticker day = local date when step 9 starts | `l0_completion_test`, `l0_progress_test` |
| AC-L0-8 | local record fields only, hidden reset, no network calls | `l0_progress_test` "one write", "hidden reset", `l0_completion_test` "no network call" |
| AC-L0-9 | normal-pace class ≤ 2 min (Ari's placeholder lengths, LIO-54) in en, pt-BR, ja | `l0_class_length_test` |
| Keys | all 15 L0 keys non-empty in en, pt-BR, ja, same set, one clip each; `shp.circle` has no color word; ja kana only; shared music/celebration sound | `l0_files_test` "L0 voice lines" |
| Tap sizes (LIO-41) | toddler 112, preschool 88, early 64, 24 apart; today 112 × 112; parent icon 40 is the only smaller target; phone 390×844 and tablet 1024×768; v6 arrows 64/52 only on a working side; character only on 1, 8, 9; card only on shape and count steps | `l0_screen_test` |

## LIO-11 tests changed
| File | Change | Why |
|---|---|---|
| `test/engine/lesson_repository_test.dart` | catalog starts L0, L1, L2; L0 has 2 sessions | L0 is the first lesson (board plan) |
| `test/progress/progress_service_test.dart` | new install starts at L0; L1/L2 tests start from a doc where L0 is done; reset returns to L0; "2 sessions in the same hour" → "1 hour apart" | L0 first; 1 hour between classes |
| `test/progress/app_restart_test.dart` | first launch starts at L0; L1/L2 restart tests start with L0 done; reset → L0 | L0 first |
| `test/ui/lesson_screen_test.dart` | **retired** "a whole session by tapping anywhere" (4 screen sizes); other tests start with L0 done; reset → L0 | the board replaced "any tap goes forward" with right = next / left = back; L0 layout is checked in `l0_counting_test` |
