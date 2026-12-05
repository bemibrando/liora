// Screen 3 (Add child) and the Edit form of screen 10 share one form
// (ADR-003 §7: one BirthdayField; v8-design §1: the under-1½ note).
import 'package:flutter/widgets.dart';

import '../a11y/a11y.dart';
import '../art/animals.dart';
import '../art/icons.dart';
import '../profiles/age.dart';
import '../profiles/child_profile.dart';
import '../theme/fonts.dart';
import '../theme/metrics.dart';
import '../theme/tokens.dart';
import 'strings.dart';
import 'ui_kit.dart';

/// What the parent entered.
class ChildDetails {
  const ChildDetails({required this.animal, required this.nickname, required this.birthday, required this.playLanguage});
  final Animal animal;

  /// Null when the field is empty.
  final String? nickname;
  final FullDate birthday;
  final String playLanguage;
}

enum ChildFormMode { add, edit }

class ChildForm extends StatefulWidget {
  const ChildForm({
    super.key,
    required this.mode,
    required this.strings,
    required this.today,
    required this.storedAgeNoteSeen,
    required this.onSubmit,
    this.initial,
    this.onAnimalTap,
    this.onBack,
  });

  final ChildFormMode mode;
  final Strings strings;

  /// The device's local date (v8-design §3), for the band, the note and the
  /// year list.
  final DateTime today;

  /// The stored `ageNoteSeen` of the profile being added or edited; false
  /// for a profile not saved yet (v8-design §1).
  final bool storedAgeNoteSeen;
  final ChildProfile? initial;
  final ValueChanged<ChildDetails> onSubmit;
  final ValueChanged<Animal>? onAnimalTap;
  final VoidCallback? onBack;

  @override
  State<ChildForm> createState() => _ChildFormState();
}

class _ChildFormState extends State<ChildForm> {
  Animal? _animal;
  String _nickname = '';
  int? _day, _month, _year;
  String? _lang;
  bool _saving = false;

  bool get _edit => widget.mode == ChildFormMode.edit;
  String get _p => _edit ? 'edit' : 'addchild';
  Strings get s => widget.strings;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    if (p != null && _edit) {
      _animal = p.animal;
      _nickname = p.nickname ?? '';
      if (p.birthday case final FullDate b) {
        _day = b.day;
        _month = b.month;
        _year = b.year;
      }
      _lang = p.playLanguage;
    }
  }

  FullDate? get _birthday =>
      _day != null && _month != null && _year != null ? FullDate(_year!, _month!, _day!) : null;

  bool get _complete => _animal != null && _birthday != null && _lang != null;

  /// The name in grown-up text: the nickname, or the animal's name.
  String get _displayName {
    final n = _nickname.trim();
    if (n.isNotEmpty) return n;
    final p = widget.initial;
    if (p?.nickname case final String n2 when n2.isNotEmpty && !_edit) return n2;
    return _animal == null ? '' : s.animal(_animal!);
  }

  void _submit() {
    if (!_complete || _saving) return;
    _saving = true;
    final n = _nickname.trim();
    widget.onSubmit(ChildDetails(
      animal: _animal!,
      nickname: n.isEmpty ? null : n,
      birthday: _birthday!,
      playLanguage: _lang!,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final tablet = isTabletSize(MediaQuery.sizeOf(context));
    final animalSize = _edit
        ? (tablet ? Metrics.animalTileEditTablet : Metrics.animalTileEditPhone)
        : (tablet ? Metrics.animalTileAddTablet : Metrics.animalTileAddPhone);
    final name = _displayName;

    final animalField = Field(
      label: _edit ? s.t('profiles.animalFor', {'name': name}) : s.t('add.animalLabel'),
      labelWidget: _edit ? NameText(s.t('profiles.animalFor'), name: name) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!_edit) ...[
          Text(s.t('add.animalHelp'), style: Txt.small()),
          const SizedBox(height: 12),
        ],
        Wrap(spacing: 14, runSpacing: 14, children: [
          for (final a in Animal.values)
            _AnimalTile(
              key: Key('$_p-animal-${a.name}'),
              animal: a,
              size: animalSize,
              selected: a == _animal,
              label: s.animal(a),
              onTap: () {
                setState(() => _animal = a);
                widget.onAnimalTap?.call(a);
              },
            ),
        ]),
      ]),
    );

    final nicknameField = Field(
      label: _edit ? s.t('profiles.nickname') : s.t('add.nickname'),
      labelWidget: _edit
          ? null
          : Text.rich(TextSpan(children: [
              TextSpan(text: s.t('add.nickname')),
              const TextSpan(text: ' '),
              TextSpan(
                  text: s.t('add.nicknameOpt'),
                  style: LioraFonts.bodyStyle(size: Metrics.labelFont, weight: FontWeight.w500, color: LioraTokens.inkSoft)),
            ])),
      child: TextInput(
        key: Key('$_p-nickname'),
        label: _edit ? s.t('profiles.nickname') : s.t('add.nickname'),
        initial: _nickname,
        placeholder: s.t('add.nicknamePh'),
        onChanged: (v) => setState(() => _nickname = v),
      ),
    );

    final b = _birthday;
    final band = b == null ? null : ageBandFor(b, widget.today);
    final nicknameNow = _nickname.trim();
    Widget? sentence;
    if (b != null && band != null) {
      final age = ageInYears(b, widget.today);
      final bandNote = s.has('add.bandNote.${band.name}') ? s.t('add.bandNote.${band.name}') : s.band(band);
      sentence = nicknameNow.isEmpty
          ? Text(s.band(band), style: Txt.small())
          : NameText(s.t(age == 1 ? 'add.ageOne' : 'add.ageOther'),
              name: nicknameNow, values: {'age': age, 'band': s.band(band), 'bandNote': bandNote}, style: Txt.small());
    }
    final note = showAgeNote(entered: b, ageNoteSeen: widget.storedAgeNoteSeen, today: widget.today);

    final birthdayField = Field(
      label: s.t('add.birthday'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        BirthdayField(
          key: const Key('birthday-field'),
          strings: s,
          today: widget.today,
          day: _day,
          month: _month,
          year: _year,
          sentence: sentence,
          onChanged: (d, m, y) => setState(() {
            _day = d;
            _month = m;
            _year = y;
          }),
        ),
        if (note) ...[
          const SizedBox(height: 10),
          AgeNote(key: const Key('age-note'), strings: s, name: nicknameNow),
        ],
      ]),
    );

    final langField = Field(
      label: s.t('add.playLang'),
      child: Wrap(spacing: 10, runSpacing: 10, children: [
        for (final code in v6Languages)
          ChipButton(
            key: Key('$_p-lang-$code'),
            label: s.langName(code),
            on: _lang == code,
            onTap: () => setState(() => _lang = code),
          ),
      ]),
    );

    final lessonField = Field(
      label: _edit ? s.t('profiles.lesson') : s.t('add.startLesson'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InputBox(child: Text(s.t('add.lesson0'), style: LioraFonts.bodyStyle(size: Metrics.inputFont))),
        const SizedBox(height: LioraTokens.s1),
        _edit
            ? NameText(s.t('profiles.lessonHelp'), name: name, style: Txt.small())
            : Text(s.t('add.lessonHelp'), style: Txt.small()),
      ]),
    );

    final submit = Pill(
      key: Key(_edit ? 'profile-edit-save' : 'addchild-save'),
      label: s.t(_edit ? 'action.save' : 'action.continue'),
      icon: _edit ? LioraIconName.check : null,
      trailingIcon: _edit ? null : LioraIconName.arrow,
      wide: true,
      onTap: _complete ? _submit : null,
    );

    if (_edit) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Pill(
            key: const Key('profile-edit-back'),
            label: s.t('action.back'),
            kind: PillKind.soft,
            small: true,
            icon: LioraIconName.back,
            onTap: widget.onBack,
          ),
        ),
        const SizedBox(height: 18),
        CardBox(
          float: true,
          sheet: true,
          padding: tablet ? const EdgeInsets.symmetric(vertical: 28, horizontal: 32) : const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            NameText(s.t('profiles.editTitle'), key: const Key('profile-edit-title'), name: name, style: Txt.h1(28)),
            const SizedBox(height: 14),
            animalField,
            nicknameField,
            birthdayField,
            langField,
            lessonField,
            submit,
          ]),
        ),
      ]);
    }

    final charBox = _CharacterBox(strings: s, animal: _animal, name: nicknameNow, tablet: tablet);
    final left = [animalField, nicknameField, birthdayField];
    final right = [charBox, langField, lessonField, const SizedBox(height: 8), submit];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.t('add.title'), style: Txt.h1()),
      const SizedBox(height: 6),
      Text(s.t('add.sub'), style: Txt.lead()),
      const SizedBox(height: 18),
      if (tablet)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left)),
          const SizedBox(width: 40),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right)),
        ])
      else
        ...[...left, ...right],
    ]);
  }
}

/// A round animal tile; the chosen one has a purple ring and a mint check.
class _AnimalTile extends StatelessWidget {
  const _AnimalTile({super.key, required this.animal, required this.size, required this.selected, required this.label, required this.onTap});
  final Animal animal;
  final double size;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tappable(
        label: label,
        selected: selected,
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: LioraTokens.surface,
                  boxShadow: [
                    if (selected) const BoxShadow(color: LioraTokens.purple500, spreadRadius: 6),
                    ...LioraTokens.shadowCard,
                  ],
                ),
                child: Padding(padding: EdgeInsets.all(size * 0.09), child: AnimalHead(animal)),
              ),
            ),
            if (selected)
              const Positioned(
                right: -8,
                bottom: -6,
                width: 30,
                height: 30,
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, color: LioraTokens.mint500),
                  child: Center(child: LioraIcon(LioraIconName.check, color: LioraTokens.ink, size: 20)),
                ),
              ),
          ]),
        ),
      );
}

/// The tint box with the child's character (screen 3, right column).
class _CharacterBox extends StatelessWidget {
  const _CharacterBox({required this.strings, required this.animal, required this.name, required this.tablet});
  final Strings strings;
  final Animal? animal;
  final String name;
  final bool tablet;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final w = tablet ? 120.0 : 108.0;
    final a = animal;
    final Widget text;
    if (a == null) {
      text = Text(s.t('add.charEmpty'), style: Txt.small());
    } else if (name.isEmpty) {
      text = Text(s.animal(a), style: Txt.small().copyWith(color: LioraTokens.ink, fontSize: 16, fontWeight: FontWeight.w800));
    } else {
      text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        NameText(s.t('add.charTitle'), name: name, style: Txt.small().copyWith(color: LioraTokens.ink, fontSize: 16, fontWeight: FontWeight.w800)),
        NameText(s.t('add.charBody'), name: name, values: {'animalDef': s.t('animal.sentence.${a.name}')}, style: Txt.small()),
      ]);
    }
    return Padding(
      padding: EdgeInsets.only(top: tablet ? 54 : 62, bottom: 18),
      child: Stack(clipBehavior: Clip.none, children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: TintBox(
            padding: EdgeInsets.fromLTRB(tablet ? 150 : 130, 14, 18, 14),
            child: Align(alignment: AlignmentDirectional.centerStart, widthFactor: 1, child: text),
          ),
        ),
        Positioned(
          left: 14,
          bottom: 8,
          width: w,
          height: w * 230 / 200,
          child: a == null
              ? const Align(
                  alignment: Alignment.bottomCenter,
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: LioraTokens.surface)),
                  ),
                )
              : Breathe(child: AnimalCharacter(a, pose: Pose.wave)),
        ),
      ]),
    );
  }
}

/// One birthday control for Add child and Edit (ADR-003 §7): day, month and
/// year, each a box that opens a list. The year list is `birthdayYears`
/// (v8-design §3); a stored year outside it is still shown as the value.
class BirthdayField extends StatefulWidget {
  const BirthdayField({
    super.key,
    required this.strings,
    required this.today,
    required this.day,
    required this.month,
    required this.year,
    required this.onChanged,
    this.sentence,
  });

  final Strings strings;
  final DateTime today;
  final int? day, month, year;
  final void Function(int? day, int? month, int? year) onChanged;

  /// The age and band sentence, shown right under the boxes.
  final Widget? sentence;

  @override
  State<BirthdayField> createState() => _BirthdayFieldState();
}

enum _Part { day, month, year }

int _daysIn(int month, int? year) {
  if (month == 2) {
    final y = year ?? 2024;
    final leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
    return leap ? 29 : 28;
  }
  return const [4, 6, 9, 11].contains(month) ? 30 : 31;
}

class _BirthdayFieldState extends State<BirthdayField> {
  _Part? _open;

  Strings get s => widget.strings;

  List<int> _options(_Part p) => switch (p) {
        _Part.day => [for (var d = 1; d <= (widget.month == null ? 31 : _daysIn(widget.month!, widget.year)); d++) d],
        _Part.month => [for (var m = 1; m <= 12; m++) m],
        _Part.year => birthdayYears(widget.today),
      };

  void _pick(_Part p, int v) {
    var d = widget.day, m = widget.month, y = widget.year;
    switch (p) {
      case _Part.day:
        d = v;
      case _Part.month:
        m = v;
      case _Part.year:
        y = v;
    }
    // A day that the new month or year doesn't have is cleared, never moved.
    if (d != null && m != null && d > _daysIn(m, y)) d = null;
    setState(() => _open = null);
    widget.onChanged(d, m, y);
  }

  String _text(_Part p, int v) => p == _Part.month ? s.month(v) : '$v';

  @override
  Widget build(BuildContext context) {
    Widget box(_Part p, int flex, String labelKey, int? value) => Expanded(
          flex: flex,
          child: SelectBox(
            key: Key('birthday-${p.name}'),
            label: s.t(labelKey),
            value: value == null ? null : _text(p, value),
            placeholder: s.t(labelKey),
            onTap: () => setState(() => _open = _open == p ? null : p),
          ),
        );

    final open = _open;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        box(_Part.day, 28, 'add.day', widget.day),
        const SizedBox(width: 10),
        box(_Part.month, 42, 'add.month', widget.month),
        const SizedBox(width: 10),
        box(_Part.year, 30, 'add.year', widget.year),
      ]),
      if (open != null) ...[
        const SizedBox(height: 8),
        _OptionList(
          part: open,
          options: _options(open),
          selected: switch (open) { _Part.day => widget.day, _Part.month => widget.month, _Part.year => widget.year },
          text: (v) => _text(open, v),
          onPick: (v) => _pick(open, v),
        ),
      ],
      if (widget.sentence != null) ...[const SizedBox(height: 8), widget.sentence!],
    ]);
  }
}

class _OptionList extends StatefulWidget {
  const _OptionList({required this.part, required this.options, required this.selected, required this.text, required this.onPick});
  final _Part part;
  final List<int> options;
  final int? selected;
  final String Function(int) text;
  final ValueChanged<int> onPick;

  @override
  State<_OptionList> createState() => _OptionListState();
}

class _OptionListState extends State<_OptionList> {
  static const _row = Metrics.listRow;
  late final _scroll = ScrollController(
    initialScrollOffset: () {
      final i = widget.selected == null ? -1 : widget.options.indexOf(widget.selected!);
      return i <= 2 ? 0.0 : (i - 2) * _row;
    }(),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Widget _option(int v) {
    final on = v == widget.selected;
    return SizedBox(
      height: _row,
      child: Tappable(
        key: Key('birthday-${widget.part.name}-$v'),
        label: widget.text(v),
        selected: on,
        press: false,
        onTap: () => widget.onPick(v),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: on ? LioraTokens.purple500 : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Expanded(
                child: Text(widget.text(v),
                    style: LioraFonts.bodyStyle(
                        size: Metrics.inputFont,
                        weight: on ? FontWeight.w800 : FontWeight.w600,
                        color: on ? LioraTokens.onBrand : LioraTokens.ink)),
              ),
              if (on) const LioraIcon(LioraIconName.check, color: LioraTokens.onBrand, size: 22),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final height = (widget.options.length * _row + 16).clamp(0.0, Metrics.yearListMaxHeight);
    return CardBox(
      float: true,
      padding: const EdgeInsets.all(8),
      child: SizedBox(
        height: height - 16,
        // Not lazy: every option is in the tree, so a test or a screen reader
        // can always reach it (at most 101 rows).
        child: SingleChildScrollView(
          key: ValueKey('birthday-list-${widget.part.name}'),
          controller: _scroll,
          child: Column(children: [for (final v in widget.options) _option(v)]),
        ),
      ),
    );
  }
}

/// The v8 under-1½ note: information, not an error. A tint box with a purple
/// info icon and ink text; one polite live region that reads the title then
/// the body; no sound.
class AgeNote extends StatelessWidget {
  const AgeNote({super.key, required this.strings, required this.name});
  final Strings strings;
  final String name;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final title = s.t('add.ageNote.title');
    final bodyTemplate = name.isEmpty ? s.t('add.ageNote.underNoName') : s.t('add.ageNote.under');
    final body = bodyTemplate.replaceAll('{name}', name);
    final style = LioraFonts.bodyStyle(size: 15, color: LioraTokens.ink, height: 1.45);
    return Semantics(
      container: true,
      liveRegion: true,
      label: '$title $body',
      child: ExcludeSemantics(
        child: TintBox(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const LioraIcon(LioraIconName.info, color: LioraTokens.purple500, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: style.copyWith(fontWeight: FontWeight.w800)),
                NameText(bodyTemplate, name: name, style: style),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
