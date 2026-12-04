// Fixed numbers and key lists for the L0 tests (contract_l0.md). They come from the
// approved sources and are written here on purpose, never read from tokens.css or the
// app, so a change in the app cannot lower the bar. This file imports no app code, so
// the data and content tests run before the class is built.
import 'dart:ui';

const l0Languages = ['en', 'pt-BR', 'ja'];

const praiseKeys = [
  'praise.01', 'praise.02', 'praise.03', 'praise.04',
  'praise.05', 'praise.06', 'praise.07', 'praise.08',
];

/// The 15 voice keys L0 uses (Noa, LIO-25, without open.0x; CTO note 1 on LIO-46).
const l0VoiceKeys = [
  'col.red', 'shp.circle', 'cnt.n.1', 'cnt.n.2', 'cnt.n.3', 'tot.3',
  ...praiseKeys, 'cal.today',
];

/// Music and sound, no words, shared by all languages (Ari, LIO-54).
const l0MusicKeys = ['music.open', 'sfx.celebration', 'music.close'];

/// Everything a full L0 run may play (AC-L0-3).
const l0Allowlist = {...l0VoiceKeys, ...l0MusicKeys};

bool isMusicClip(String id) => id.startsWith('music.') || id.startsWith('sfx.');

// Board's step table (l0-class-plan, LIO-19).
const colorSteps = [2, 5];
const shapeSteps = [3, 6];
const countSteps = [4, 7];
const tapSteps = [2, 3, 5, 6];
const characterSteps = [1, 8, 9];

// Timings (AC-L0-2, AC-L0-4, AC-L0-5, class plan, preview v6 screen 7).
const sideTapGuard = Duration(milliseconds: 600);
const openingMin = Duration(seconds: 2), openingMax = Duration(seconds: 3);
const celebrationMin = Duration(milliseconds: 2500), celebrationMax = Duration(seconds: 4);
const homeMin = Duration(milliseconds: 1500), homeMax = Duration(seconds: 3);
const helpMin = Duration(seconds: 7), helpMax = Duration(seconds: 9); // "about 8 s"
const helpToddlerMin = Duration(seconds: 10), helpToddlerMax = Duration(seconds: 12);
const totalHoldAtLeast = Duration(milliseconds: 1200); // "about 1.5 s"
const classCeiling = Duration(minutes: 2); // AC-L0-9, normal pace

// Sizes in dp / pt (LIO-41, handoff-spec-v6 "Lesson 0 class look").
const todayTarget = 112.0;
const circleTablet = 170.0, circlePhone = 130.0;
const arrowTablet = 64.0, arrowPhone = 52.0;
const parentIconSize = 40.0;
const minGap = 24.0;
const phone = Size(390, 844);
const tablet = Size(1024, 768);

// Colors (tokens.css values copied here on purpose).
const learnRed = Color(0xFFE8322E);
const l0Neutral = Color(0xFFB9B0A4);
const otherLearnColors = [Color(0xFF2459E0), Color(0xFFFFCC00)]; // blue, yellow

/// Ari's placeholder clip lengths in seconds (LIO-54, 3 Dec). Replace with the
/// recorded lengths when Ari delivers them and re-run AC-L0-9.
const placeholderSeconds = <String, Map<String, double>>{
  'en': {
    'col.red': 0.79, 'shp.circle': 1.43, 'cnt.n.1': 0.79, 'cnt.n.2': 0.79,
    'cnt.n.3': 0.79, 'tot.3': 1.75, 'praise.01': 1.11, 'praise.02': 1.43,
    'praise.03': 1.43, 'praise.04': 1.75, 'praise.05': 1.43, 'praise.06': 1.11,
    'praise.07': 1.75, 'praise.08': 1.11, 'cal.today': 1.43,
    'music.open': 8.30, 'sfx.celebration': 2.75, 'music.close': 8.10,
  },
  'pt-BR': {
    'col.red': 1.43, 'shp.circle': 1.75, 'cnt.n.1': 0.79, 'cnt.n.2': 0.79,
    'cnt.n.3': 0.79, 'tot.3': 1.75, 'praise.01': 1.11, 'praise.02': 1.75,
    'praise.03': 1.75, 'praise.04': 2.39, 'praise.05': 1.75, 'praise.06': 1.11,
    'praise.07': 2.39, 'praise.08': 1.43, 'cal.today': 2.39,
    'music.open': 8.30, 'sfx.celebration': 2.75, 'music.close': 8.10,
  },
  'ja': {
    'col.red': 0.83, 'shp.circle': 0.83, 'cnt.n.1': 0.83, 'cnt.n.2': 0.63,
    'cnt.n.3': 0.83, 'tot.3': 1.83, 'praise.01': 1.23, 'praise.02': 1.23,
    'praise.03': 1.03, 'praise.04': 2.23, 'praise.05': 1.43, 'praise.06': 1.03,
    'praise.07': 2.03, 'praise.08': 2.03, 'cal.today': 2.03,
    'music.open': 8.30, 'sfx.celebration': 2.75, 'music.close': 8.10,
  },
};

/// Color words that must never be in `shp.circle` (and failure words that must never
/// be in any L0 line), per language. Lower case; checked as substrings.
const colorWords = <String, List<String>>{
  'en': ['red', 'blue', 'yellow', 'green', 'purple', 'orange', 'pink', 'brown', 'grey', 'gray', 'white', 'black'],
  'pt-BR': ['vermelh', 'azul', 'amarel', 'verde', 'roxo', 'roxa', 'laranja', 'rosa', 'marrom', 'cinza', 'branc', 'pret'],
  'ja': ['あか', 'あお', 'きいろ', 'みどり', 'むらさき', 'おれんじ', 'オレンジ', 'ぴんく', 'ピンク', 'ちゃいろ', 'しろ', 'くろ', '赤', '青', '黄', '緑'],
};
const failureWords = <String, List<String>>{
  'en': ['wrong', 'fail', 'try again', 'oops', 'no!', 'mistake'],
  'pt-BR': ['errado', 'errou', 'erro', 'tente de novo', 'tenta de novo', 'falhou', 'não!'],
  'ja': ['ちがう', 'ちがうよ', 'だめ', 'まちがい', 'もういちど', 'ざんねん'],
};
