/// Layout sizes read from the board-approved previews (v6 on LIO-17, v8 on
/// LIO-77) that tokens.css does not name. Each value cites where it is in
/// the preview, so a change goes back through Mei. Colours and the tap
/// minimums are never here: they come from tokens.css (LioraTokens).
abstract final class Metrics {
  // Buttons (.btn, .btn.sm, .chip, .inp)
  static const pillHeight = 60.0; // .btn min-height
  static const pillSmallHeight = 48.0; // .btn.sm, .chip min-height
  static const pillPadding = 28.0; // .btn padding 0 28px
  static const pillSmallPadding = 18.0; // .btn.sm padding 0 18px
  static const pillFont = 20.0; // .btn font-size
  static const pillSmallFont = 16.0; // .btn.sm font-size
  static const chipFont = 15.0; // .chip font-size
  static const inputHeight = 56.0; // .inp min-height
  static const inputFont = 17.0; // .inp font-size
  static const labelFont = 15.0; // .field > label
  static const lipPressed = 4.0; // .btn:active translateY(4px)

  // Grown-up setup pages (setupPage)
  static const setupMaxWidth = 640.0; // pwrap max-width (Welcome, offline)
  static const addChildMaxWidthTablet = 980.0; // Add child maxW, tablet
  static const addChildMaxWidthPhone = 620.0; // Add child maxW, phone

  // Child screens
  static const parentIcon = 40.0; // .parent-ico
  static const parentIconInset = 20.0; // tablet: top 20, right 20
  static const parentIconTopPhone = 58.0; // phone: top 58, right 22
  static const parentIconRightPhone = 22.0;
  static const roundButtonInset = 24.0; // speaker / house: top 24, left 24 (tablet)
  static const roundButtonTopPhone = 58.0; // phone: top 58, left 20
  static const roundButtonLeftPhone = 20.0;
  static const roundChildButtonFloor = 72.0; // spkOf: never under 72
  static const holdToOpen = Duration(seconds: 2); // the ⚙ hold (board, v4)

  // Picker (render code of screen 5)
  static const pickerFewTablet = 210.0;
  static const pickerFewPhone = 170.0;
  static const pickerManyTablet = 140.0;
  static const pickerManyPhoneFloor = 112.0; // max(112, band), CTO LIO-97 #2
  static const pickerFewGapTablet = 56.0;
  static const pickerFewGapPhone = 30.0;
  static const pickerManyGapTablet = 36.0;
  static const pickerManyGapPhone = 28.0;

  // Home (startHub)
  static const startCardTablet = (360.0, 236.0);
  static const startCardPhone = (320.0, 224.0);
  static const playButtonTablet = 148.0;
  static const playButtonPhone = 140.0;
  static const characterTablet = 250.0;
  static const characterPhone = 220.0;

  // Gate (screen 9)
  static const gateKey = (84.0, 64.0); // .keypad 84 wide, .key 64 tall
  static const gateKeyGap = 14.0;
  static const gateSlot = (56.0, 66.0); // .digits i
  static const gateCardTablet = 460.0;
  static const gateCardPhone = 350.0;

  // Parent area (paShell)
  static const railWidth = 230.0; // tablet rail
  static const tabHeightTablet = 52.0;
  static const tabHeightPhone = 60.0;
  static const avatar = 56.0; // .rowcard .av
  static const sliderWidthTablet = 220.0;
  static const sliderWidthPhone = 130.0;
  static const sliderTrack = 14.0;
  static const sliderThumb = 30.0;
  static const dialogMaxWidth = 460.0;
  static const animalTileAddTablet = 72.0; // animalPicker on Add child
  static const animalTileAddPhone = 64.0;
  static const animalTileEditTablet = 64.0; // animalPicker on Edit
  static const animalTileEditPhone = 56.0;
  static const yearListMaxHeight = 300.0; // v8 yearList
  static const listRow = 48.0; // v8 year list rows

  // Breakpoint between the phone and tablet layouts of the preview.
  static const tabletMinWidth = 600.0;
}
