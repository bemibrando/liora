# Project Scope — Liora, a Children's Learning App

> Status: **Draft v0.4** (2026-11-28). Based on the whiteboard sketch plus answers on age, languages, offline, pricing and the first version. v0.4 adds detailed v1 features (§5) and the play flow (§6). Items marked **[?]** are my reading and need confirmation.

## 1. Summary

A mobile learning app for phones and tablets, for children aged **1.5 to 8**. A parent creates an account and adds up to 10 child profiles. Each child works through three learning tracks: **Math**, **Shapes** and **Colors**. Each track is a sequence of levels that gets harder. Progress unlocks rewards (wearable items, colors) that the child uses to customize their character's appearance. The app launches in **Brazilian Portuguese, English and Japanese**, works **partially offline**, and is **free with no ads**.

## 1.1 First Version (v1 / MVP)

The first release is deliberately small:

| In v1 | Detail |
|---|---|
| **Colors** | **3 colors**: red, blue, yellow **[?]**. 7 levels (see §5.3) |
| **Math — counting** | Count from **1 to 10**. 7 levels (see §5.4) |
| **Accounts** | Parent account, up to 10 child profiles, profile picker, parental gate |
| **Languages** | pt-BR, English, Japanese (text + voice-over) |
| **Offline** | Both activities playable offline; progress syncs when online |
| **Character** | Basic character, with the 3 colors as the first rewards **[?]** |
| **Parent area** | Profiles, per-child progress, language, sound, daily time limit **[?]** |

Everything else in this document (more colors, counting to 20, +/−, ×/÷, Shapes, animals, sound memory, picture book, wearables) comes **after v1**.

## 2. Users

| User | Role |
|---|---|
| **Parent** | Owns the account, creates and manages child profiles, sees progress. |
| **Child (1.5–8)** | Plays the learning activities with their own profile. |

### 2.1 Age bands
Ages 1.5 to 8 cover very different abilities, so the design splits them into bands **[?]**:

| Band | Ages | Can read? | Design rules |
|---|---|---|---|
| **Toddler** | 1.5–3 | No | No text at all. Voice instructions, big tap targets, simple tap/drag, no failure states. |
| **Preschool** | 3–5 | Starting | Voice-first, text as support. Counting, colors, shapes. |
| **Early school** | 5–8 | Yes | Text plus voice. Addition, subtraction, then multiplication and division. |

The child's **birthday** in the profile picks the starting band and level. The band is worked out from the birthday's **month and year**; the day is not needed for it (see §3.1). The parent can change it.

## 3. Accounts & Profiles

- **Parent account**: sign-up and login are for the parent only.
- **Up to 10 child profiles** per parent account. Each has:
  - **Birthday, full date: day, month and year** (three pickers; sets the starting band and level). See §3.1.
  - **Gender** (used for the default character **[?]**)
  - **Username** (display name; no child login or password **[?]**)
  - **Profile picture**: an animal/character icon the parent picks, so toddlers can find themselves in the picker.
  - **Language** (pt-BR, EN or JA)

### 3.1 Birthday (full date) — board decision, 2026-12-04 (LIO-58)

- For each child the parent enters the **full birthday: day, month and year** (three pickers, as in the approved UI preview v6, screen 3 "Add child").
- **Why the day is collected.** The only candidate use of the day is an **optional birthday-day greeting**. Everything else that uses the birthday works with month and year alone: the **age band**, the **start lesson** and the **age shown in the parent area**.
- **A conscious board choice.** Bea (CPO) recommended collecting **month and year only**, for data minimisation: Lex found the day hard to justify under LGPD art. 6 III and art. 14 §4 and GDPR art. 5(1)(c) (LIO-55), and Eli found no learning need for it (LIO-57). The board weighed this and decided on **2026-12-04 (LIO-58)** to keep the full date. The decision stands until the board changes it.
- The birthday-day greeting is named here only as the reason for the day. Building it is not part of this decision; if wanted, it goes through the normal flow (UI preview, board approval).
- Related records: decision log and risk-register entry (a human lawyer may still call the day unnecessary) by Gil, LIO-79; purpose, written reason and conditions in the data register by Lex, LIO-81.

### 3.2 Switching and the parental gate

- Switch between children from a picture-based profile picker (toddlers can't read names).
- **Parental gate** (e.g., "hold for 3 seconds" or a simple adult question) before settings, account and anything that leaves the app.

## 4. Learning Tracks

### 4.1 Math

| Stage | Content | Range | Age band |
|---|---|---|---|
| 1. Counting | Count points/sprites on screen (**v1: 1–10**) | up to ~20 | Toddler → Preschool |
| 2. Simple +/− | Addition and subtraction with pictures | up to ~50 | Preschool |
| 3. Numbers +/− | Addition and subtraction with written numbers | up to ~100 | Early school |
| 4. × / ÷ | Multiplication and division | TBD | Early school (7–8) |

### 4.2 Shapes ("Formats")
1. **Objects**: recognize shapes in everyday objects. Some objects are **wearable** and unlock as items for the character's appearance.
2. **Animals**: shapes in animals, plus a **sound-memory game (音記憶)** where the child matches animals to their sounds **[?]**.
3. **Picture book**: an illustrated scene/storybook where the child finds shapes **[?]**.

### 4.3 Colors
- Learn and identify colors. Suitable from the toddler band.
- **v1: 3 colors** (red, blue, yellow **[?]**). More colors in later versions.
- Colors learned unlock options to color the character's **appearance**.

## 5. v1 Features in Detail

### 5.1 Building blocks

Every activity is made of the same pieces, so new tracks later reuse them:

| Term | Meaning |
|---|---|
| **Track** | A subject: Colors or Counting in v1. |
| **Level** | A numbered step in a track (Colors 1–7, Counting 1–7). Completing it unlocks the next. |
| **Round** | One level play-through: **5 questions, about 2–3 minutes**. Short enough for a toddler's attention span. |
| **Question** | One spoken instruction plus one answer ("Find the red one!" → tap the apple). |
| **Mini-game type** | The interaction used by a question: *tap the right one*, *sort/drag*, *count along*, *how many?*, *make N*. |

### 5.2 Rules every activity follows

- **Voice first.** Every question is spoken. A **speaker button** is always on screen to hear it again. If the child does nothing for **~6 seconds**, the instruction repeats with a hint animation.
- **No failure states.** No lives, no timers, no "game over", no buzzer sounds. Progress is never lost.
- **Gentle wrong answers.** Wrong tap → the item wiggles, the voice gently repeats ("That's blue. Find **red**!"). After **2 misses** the right answer glows, and the child taps it to continue. The question still counts as learned-with-help.
- **Big celebration for right answers.** Sound, sparkle and a short spoken praise. Praise lines rotate so they don't get boring.
- **Band adjustments** (same content, different difficulty):

| | Toddler | Preschool | Early school |
|---|---|---|---|
| Choices per question | 2 | 3 | 4 |
| Interactions | Tap only | Tap and drag | Tap and drag |
| Numerals on screen | No | After Counting 3 | Yes |
| Text on screen | None | Short labels | Labels + instructions |
| Starts at | Level 1 | Level 1 | Level 3 **[?]** |

- **Mastery and adapting.** A level is **mastered** when the child gets **4 of 5** questions right without help. Mastered → next level unlocks. If the child needs help on 3+ questions twice in a row, the app quietly offers the previous level again. Parents can unlock any level from the parent area.

### 5.3 Colors track (v1 — red, blue, yellow)

| Level | Name | Mini-game | What the child does |
|---|---|---|---|
| 1 | Meet red | Tap the right one | Tap every red thing in a scene (apple, car, ball). No wrong choices yet. |
| 2 | Meet blue | Tap the right one | Same, for blue. |
| 3 | Meet yellow | Tap the right one | Same, for yellow. |
| 4 | Red or blue? | Tap the right one | "Find the red one!" with red and blue items. |
| 5 | All three | Tap the right one | Pick from red, blue and yellow items. |
| 6 | Sort it out | Sort/drag | Drag items into the matching color basket. (Toddler: tap the basket instead of drag.) |
| 7 | Color mix review | Mixed | Mix of all question types from levels 4–6. |

**Reward:** finishing *Meet red*, *Meet blue* and *Meet yellow* each **unlocks that color for the character** (§5.5).

### 5.4 Counting track (v1 — 1 to 10)

| Level | Name | Mini-game | What the child does |
|---|---|---|---|
| 1 | Count to 3 | Count along | Tap each object; it lights up and the voice says "one, two, three". |
| 2 | Count to 5 | Count along | Same, up to 5. |
| 3 | How many? (1–5) | How many? | Count the objects, then tap the right amount (dots for toddlers, numerals for older children). |
| 4 | Count to 10 | Count along | Count-along up to 10. |
| 5 | How many? (1–10) | How many? | Same as level 3, up to 10. |
| 6 | Make it N | Make N | "Put 4 fish in the bowl!" Drag (or tap) objects in; the voice counts as they land. |
| 7 | Counting review | Mixed | Mix of levels 3–6. |

**Reward:** each completed counting level gives a **star**. Every 3 stars unlocks a **sticker** for the character's background **[?]**.

### 5.5 Character (v1)

- One **basic character** per child, chosen at profile setup (2–3 starting looks; **gender** may pick the default look **[?]**).
- The character lives on the child's **home screen** and reacts: waves when the profile opens, cheers after a round.
- **Wardrobe screen**: the child taps an unlocked color, then taps a part of the character (shirt, hat, shoes) to paint it. Locked colors show as grey paint pots with a padlock.
- No shop, no currency, no purchases. Everything is earned by playing.

### 5.6 Parent area (behind the parental gate)

- **Profiles**: add, edit or remove children (name, picture, birthday, language).
- **Progress per child**: levels completed per track, stars earned, time played this week.
- **Settings**: app language for the parent area, sound/music volume, **daily time limit** (off by default) **[?]**.
- **Account**: email, password, delete account and all data (required for children's-privacy compliance).

## 6. Play Flow

### 6.1 First launch (parent, online)

1. **Welcome** → choose the parent's language.
2. **Create parent account** (email + password) and accept the privacy notice.
3. **Add the first child**: picture, name, birthday (day, month, year), language. The birthday sets the band and starting level.
4. **Download** the voice pack for that child's language (core content ships with the app).
5. **"Hand the device to your child"** screen → the child's home screen opens.

### 6.2 Every launch after that

```mermaid
flowchart TD
    A[Open app] --> B{More than one child?}
    B -- No --> D[Child home]
    B -- Yes --> C[Profile picker: tap your picture]
    C --> D
    D --> E[Tap a track door: Colors or Counting]
    D --> W[Wardrobe: paint the character]
    D --> G[Parental gate icon] --> P[Parent area]
    E --> F[Level map: next level glows]
    F --> R[Round: 5 questions]
    R --> S[Celebration + reward]
    S --> T{Time limit reached?}
    T -- No --> F
    T -- Yes --> Z[Bedtime screen: character waves goodbye]
```

### 6.3 Child home screen

- The **character** in the middle.
- Two big **track doors**: Colors (paint pot) and Counting (number blocks). Each shows a small star count.
- A **wardrobe** button (hanger).
- A small, hard-to-hit **parent icon** in a corner, which opens the parental gate.
- **No text needed**: every button says its name aloud when tapped once, and opens on the second tap **[?]**.

### 6.4 Inside a round

1. The level map opens with the **next level glowing**. Tapping it starts the round (or the child can replay any finished level).
2. The character introduces the level in one spoken sentence.
3. **5 questions**, using the rules in §5.2.
4. **End of round**: celebration, stars, and any unlock (e.g., "You unlocked **red**! Let's paint!" with a shortcut to the wardrobe).
5. Back to the level map.

### 6.5 Leaving and coming back

- The child can leave a round any time with a **home button**. Progress inside an unfinished round isn't saved, but finished levels always are.
- Everything is saved on the device right away and **syncs when online** (§8).
- **Daily time limit**: when it's reached, the current round finishes and then the **bedtime screen** shows. Only a parent (through the gate) can extend it.

## 7. Languages

- **Launch languages: Brazilian Portuguese (pt-BR), English, Japanese.**
- Because young children can't read, **every instruction is spoken**, so each language needs a full set of **recorded voice-overs**, not just translated text.
- Number words, color names, shape names and animal names are recorded in all three languages.
- **v1 voice-over list per language** (rough): ~15 instructions, numbers 1–10, 3 color names, ~10 praise lines, ~5 hint lines, character intros for 14 levels, home-screen button names. About **60–80 clips per language**.
- Japanese: kana for the youngest readers, with kanji kept to a minimum **[?]**.
- Language is set per child profile, so siblings can learn in different languages **[?]**.
- Text and audio live in separate language files from day one, so more languages can be added later.

## 8. Offline Behavior (partial offline)

| Works offline | Needs internet |
|---|---|
| Playing all downloaded activities | Parent sign-up and login |
| Earning rewards and changing the character | Adding or editing child profiles **[?]** |
| Saving progress on the device | Syncing progress between devices |
| Switching between child profiles | Downloading new content or language packs |

- Progress is saved on the device first, then **synced when back online**.
- The parent must be online the first time (account creation and initial download).
- Core content ships with the app. Extra content or language packs may download later **[?]**.

## 9. Platforms

- **iOS and Android**, phones and tablets (layouts for both sizes).
- Tech stack: **TBD**. It needs a shared codebase, offline storage with sync, and good audio playback (e.g., Flutter or React Native).

## 10. Pricing

- **Free. No ads.** No in-app purchases in v1 **[?]**.
- No ads also means no ad-tracking SDKs, which makes the children's privacy review simpler.
- Running costs (backend for accounts and sync, app store fees) are paid by the project. How to fund it long term is open.

## 10.1 Out of Scope (v1)

- Child-to-child chat or any social features.
- Ads (never, not just in v1).
- In-app purchases.
- All activities beyond 3 colors and counting 1–10 (see 1.1).
- Web/desktop version.
- Teacher/classroom accounts.
- Languages beyond PT/EN/JA.

## 11. Open Questions

1. **App name**: the folder is now named "Liora". Is that the app's name?
2. **The 3 colors**: red, blue and yellow?
3. **Character in v1**: is the character and reward loop part of v1, or does it come later?
4. **Parent dashboard**: is §5.6 enough (progress, time played, time limit)?
5. **Picture book** (book icon in the sketch): what exactly does it contain?
6. **Gender field**: is it required, and what is it used for?
7. **Privacy compliance**: LGPD (Brazil) is likely first. Which other stores/countries at launch: US (COPPA), Japan (APPI), EU (GDPR-K)?
8. **Art & audio**: who creates the sprites, character and voice-overs in three languages?
9. **Round length**: are 5 questions per round right, or should toddlers get 3?
10. **Counting rewards**: stars and stickers (§5.4), or something else?
11. **Tap-twice buttons** (§6.3): good for toddlers, or too slow for older children?

## 12. Milestones

**v1 (MVP)**
1. **M1 — Foundations**: parent account, child profiles, profile picker, parental gate, language setup (pt-BR/EN/JA), offline storage and sync.
2. **M2 — Activity engine**: rounds, questions, the 5 mini-game types, voice playback, mastery rules (§5.1–5.2).
3. **M3 — Colors**: 7 levels with voice-overs in all three languages.
4. **M4 — Counting 1–10**: 7 levels with voice-overs in all three languages.
5. **M5 — Character & parent area**: home screen, wardrobe, color unlocks, progress and settings.
6. **M6 — Release v1**: store listings in three languages, privacy review, launch.

**After v1**
7. More colors, counting to 20.
8. Math +/−, ×/÷.
9. Shapes: objects, wearables, animals, sound memory, picture book.
