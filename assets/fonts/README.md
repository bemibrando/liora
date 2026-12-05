# Bundled fonts (SIL Open Font License 1.1)

From the official google/fonts repo, main @ 4662aa00aa3cbe69de11428b65ead922c2ab9683 (4 Dec 2026).
Each font's licence is next to it and is registered in the app's licence list (`lib/theme/fonts.dart`).

| File | Family | Source | SHA-256 of the file here |
|---|---|---|---|
| `Baloo2[wght].ttf` | Baloo 2 | `ofl/baloo2`, unchanged | `d47a6852548059b1db49a1319d06d499d546c3fa2237cf9eee9c43c8abb025c2` |
| `Nunito[wght].ttf` | Nunito | `ofl/nunito`, unchanged | `bb55a5ca5c2042335b3991af27c4d0705d0ef41cac6164ac737fd8f2a1e85207` |
| `MPLUSRounded1c-Regular.ttf`, `-Bold.ttf`, `-ExtraBold.ttf` | M PLUS Rounded 1c | `ofl/mplusrounded1c`, **subset** by `tool/fonts/subset.py` (source hashes pinned there) | regenerate, don't edit |

The JA subset keeps only the characters in `assets/i18n/ja/**`, printable ASCII and JA punctuation
(Kai's conditions on LIO-73). After any change to the `ja` text, run the script again; CI fails if a
character is missing. Lex to confirm the OFL Reserved Font Name check for the subset (LIO-73, condition 5).
