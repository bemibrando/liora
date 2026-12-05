// Screens 10 Profiles, 11 Progress and 12 Settings (preview v6 "pa-*", v8
// for 10 and 11; ADR-003 §1, §4, §6). Calm grown-up screens: 48 pt targets,
// every label from the language files, tabs first in the reading order.
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../a11y/a11y.dart';
import '../art/animals.dart';
import '../art/icons.dart';
import '../flow/flow.dart';
import '../play/play.dart';
import '../profiles/age.dart';
import '../profiles/child_profile.dart';
import '../profiles/profile_store.dart';
import '../progress/progress_service.dart';
import '../theme/fonts.dart';
import '../theme/metrics.dart';
import '../theme/tokens.dart';
import 'child_form.dart';
import 'strings.dart';
import 'ui_kit.dart';

/// The name grown-ups see: the nickname, or the animal's name.
String displayName(ChildProfile c, Strings s) {
  final n = c.nickname?.trim() ?? '';
  return n.isNotEmpty ? n : s.animal(c.animal);
}

class ParentArea extends StatefulWidget {
  const ParentArea({
    super.key,
    required this.strings,
    required this.tab,
    required this.children,
    required this.settings,
    required this.store,
    required this.play,
    required this.clock,
    required this.onTab,
    required this.onBackToPlay,
    required this.onAddChild,
    required this.onChanged,
    required this.onSettings,
    required this.onAnimalTap,
  });

  final Strings strings;
  final ParentTab tab;
  final List<ChildProfile> children;
  final AppSettings settings;
  final ProfileStore store;
  final ChildPlay play;
  final Clock clock;
  final ValueChanged<ParentTab> onTab;
  final VoidCallback onBackToPlay;
  final VoidCallback onAddChild;

  /// After a profile was saved or removed: the shell reloads.
  final Future<void> Function() onChanged;
  final Future<void> Function(AppSettings) onSettings;
  final ValueChanged<Animal> onAnimalTap;

  @override
  State<ParentArea> createState() => _ParentAreaState();
}

class _ParentAreaState extends State<ParentArea> {
  String? _editing;
  String? _removing;
  String? _progressChild;
  bool _busy = false;

  Strings get s => widget.strings;
  DateTime get _today => widget.clock.now().toLocal();

  ChildProfile? _child(String? id) {
    for (final c in widget.children) {
      if (c.id == id) return c;
    }
    return null;
  }

  void _tab(ParentTab t) {
    setState(() {
      _editing = null;
      _removing = null;
    });
    widget.onTab(t);
  }

  Future<void> _save(ChildProfile before, ChildDetails d) async {
    if (_busy) return;
    _busy = true;
    var p = d.nickname == null ? before.withoutNickname() : before.copyWith(nickname: d.nickname);
    p = p.copyWith(
      animal: d.animal,
      birthday: d.birthday,
      playLanguage: d.playLanguage,
      ageNoteSeen: ageNoteSeenAfterSave(before: before.ageNoteSeen, saved: d.birthday, today: _today),
    );
    await widget.store.update(p);
    await widget.onChanged();
    _busy = false;
    if (mounted) setState(() => _editing = null);
  }

  Future<void> _remove(String id) async {
    if (_busy) return;
    _busy = true;
    await widget.store.remove(id);
    await widget.onChanged();
    _busy = false;
    if (mounted) {
      setState(() {
        _removing = null;
        if (_progressChild == id) _progressChild = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tablet = isTabletSize(MediaQuery.sizeOf(context));
    final removing = _child(_removing);

    final tabs = [
      for (final (t, icon, key) in const [
        (ParentTab.profiles, LioraIconName.people, 'pa.tabProfiles'),
        (ParentTab.progress, LioraIconName.chart, 'pa.tabProgress'),
        (ParentTab.settings, LioraIconName.sliders, 'pa.tabSettings'),
      ])
        _Tab(
          key: Key('pa-tab-${t.name}'),
          label: s.t(key),
          icon: icon,
          on: widget.tab == t,
          tablet: tablet,
          onTap: () => _tab(t),
        ),
    ];
    final back = Pill(
      key: const Key('pa-back-to-play'),
      label: s.t('pa.backToPlay'),
      kind: PillKind.soft,
      small: true,
      icon: LioraIconName.back,
      onTap: widget.onBackToPlay,
    );

    final body = switch (widget.tab) {
      ParentTab.profiles => _profiles(tablet),
      ParentTab.progress => _progress(tablet),
      ParentTab.settings => _settings(tablet),
    };

    final Widget page;
    if (tablet) {
      page = Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          sortKey: const OrdinalSortKey(0),
          container: true,
          explicitChildNodes: true,
          child: Container(
            width: Metrics.railWidth,
            color: LioraTokens.surfaceTint,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                child: Text(s.t('pa.title'), style: LioraFonts.displayStyle(size: 20)),
              ),
              for (final t in tabs) Padding(padding: const EdgeInsets.only(bottom: 8), child: t),
              const Spacer(),
              Align(alignment: AlignmentDirectional.centerStart, child: back),
            ]),
          ),
        ),
        Expanded(
          child: Semantics(
            sortKey: const OrdinalSortKey(1),
            container: true,
            explicitChildNodes: true,
            child: SingleChildScrollView(
              clipBehavior: Clip.none,
              padding: const EdgeInsets.fromLTRB(36, 34, 36, 40),
              child: body,
            ),
          ),
        ),
      ]);
    } else {
      page = Stack(fit: StackFit.expand, children: [
        Positioned.fill(
          top: 48,
          bottom: 100,
          child: Semantics(
            sortKey: const OrdinalSortKey(1),
            container: true,
            explicitChildNodes: true,
            child: SingleChildScrollView(
              clipBehavior: Clip.none,
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(children: [
                    Expanded(
                      child: Text(s.t('pa.title'),
                          style: LioraFonts.displayStyle(size: 18, color: LioraTokens.inkSoft)),
                    ),
                    back,
                  ]),
                ),
                body,
              ]),
            ),
          ),
        ),
        const Positioned(left: 0, right: 0, top: 0, height: 48, child: ColoredBox(color: LioraTokens.surfaceCalm)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Semantics(
            sortKey: const OrdinalSortKey(0),
            container: true,
            explicitChildNodes: true,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: LioraTokens.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(LioraTokens.radiusSheet)),
                boxShadow: LioraTokens.shadowCard,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 30),
                child: Row(children: [
                  for (final (i, t) in tabs.indexed) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(child: t),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ]);
    }

    return Stack(fit: StackFit.expand, children: [
      const ColoredBox(color: LioraTokens.surfaceCalm),
      ExcludeSemantics(excluding: removing != null, child: page),
      if (removing != null) _removeSheet(removing),
    ]);
  }

  // --- 10 · Profiles ---------------------------------------------------------

  Widget _profiles(bool tablet) {
    final editing = _child(_editing);
    if (editing != null) {
      return ChildForm(
        key: ValueKey('edit-${editing.id}'),
        mode: ChildFormMode.edit,
        strings: s,
        today: _today,
        initial: editing,
        storedAgeNoteSeen: editing.ageNoteSeen,
        onAnimalTap: widget.onAnimalTap,
        onBack: () => setState(() => _editing = null),
        onSubmit: (d) => _save(editing, d),
      );
    }
    final n = widget.children.length;
    final full = n >= ProfileStore.maxProfiles;
    final count = s.t('profiles.count', {'n': n});
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.t('profiles.title'), style: Txt.h1()),
      const SizedBox(height: 6),
      Text(s.t('profiles.sub'), style: Txt.lead()),
      const SizedBox(height: 18),
      for (final c in widget.children) _row(c, tablet),
      const SizedBox(height: 4),
      Pill(
        key: const Key('add-child'),
        label: '${s.t('profiles.add')} $count',
        icon: LioraIconName.plus,
        wide: true,
        onTap: full ? null : widget.onAddChild,
        text: Wrap(alignment: WrapAlignment.center, spacing: 6, children: [
          Text(s.t('profiles.add')),
          Text(count, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      ),
      if (full) ...[
        const SizedBox(height: 10),
        Text(s.t('profiles.full'), style: Txt.small()),
      ],
    ]);
  }

  Widget _row(ChildProfile c, bool tablet) {
    final name = displayName(c, s);
    final b = c.birthday;
    final date = b is FullDate ? s.date(b) : '';
    final buttons = Wrap(spacing: 10, runSpacing: 10, children: [
      Pill(
        key: Key('profile-edit-${c.id}'),
        label: s.t('profiles.editTitle', {'name': name}),
        text: Text(s.t('action.edit')),
        kind: PillKind.soft,
        small: true,
        icon: LioraIconName.edit,
        onTap: () => setState(() => _editing = c.id),
      ),
      Pill(
        key: Key('profile-remove-${c.id}'),
        label: s.t('profiles.removeConfirm', {'name': name}),
        text: Text(s.t('action.remove')),
        kind: PillKind.soft,
        small: true,
        textColor: LioraTokens.danger600,
        onTap: () => setState(() => _removing = c.id),
      ),
    ]);
    final meta = Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        NameText('{name}', name: name, style: LioraFonts.bodyStyle(size: 18, weight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(
          s.t('profiles.row', {'date': date, 'band': s.band(ageBandFor(b, _today)), 'lang': s.langName(c.playLanguage)}),
          style: LioraFonts.bodyStyle(size: 14, color: LioraTokens.inkSoft),
        ),
      ]),
    );
    final avatar = _Avatar(animal: c.animal, size: Metrics.avatar);
    return Padding(
      key: Key('profile-row-${c.id}'),
      padding: const EdgeInsets.only(bottom: 14),
      child: CardBox(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
        child: tablet
            ? Row(children: [avatar, const SizedBox(width: 16), meta, const SizedBox(width: 16), Flexible(child: buttons)])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [avatar, const SizedBox(width: 16), meta]),
                const SizedBox(height: 12),
                Padding(padding: const EdgeInsets.only(left: 72), child: buttons),
              ]),
      ),
    );
  }

  Widget _removeSheet(ChildProfile c) {
    final name = displayName(c, s);
    return Positioned.fill(
      child: ColoredBox(
        color: LioraTokens.scrimDialog,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Metrics.dialogMaxWidth),
              child: Semantics(
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                label: s.t('profiles.removeTitle', {'name': name}),
                child: DecoratedBox(
                  key: const Key('remove-sheet'),
                  decoration: BoxDecoration(
                    color: LioraTokens.surface,
                    borderRadius: BorderRadius.circular(LioraTokens.radiusSheet),
                    boxShadow: LioraTokens.shadowFloat,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      NameText(s.t('profiles.removeTitle'), name: name, style: Txt.h2()),
                      const SizedBox(height: 6),
                      NameText(s.t('profiles.removeBody'), name: name, style: Txt.body().copyWith(height: 1.45)),
                      const SizedBox(height: 20),
                      Row(children: [
                        Expanded(
                          child: Pill(
                            key: const Key('remove-cancel'),
                            label: s.t('action.cancel'),
                            kind: PillKind.soft,
                            small: true,
                            wide: true,
                            onTap: () => setState(() => _removing = null),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Pill(
                            key: const Key('remove-confirm'),
                            label: s.t('profiles.removeConfirm', {'name': name}),
                            text: NameText(s.t('profiles.removeConfirm'), name: name, textAlign: TextAlign.center),
                            kind: PillKind.danger,
                            small: true,
                            wide: true,
                            icon: LioraIconName.del,
                            onTap: () => _remove(c.id),
                          ),
                        ),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- 11 · Progress ----------------------------------------------------------

  Widget _progress(bool tablet) {
    final kids = widget.children;
    final selected = _child(_progressChild) ?? (kids.isEmpty ? null : kids.first);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.t('progress.title'), style: Txt.h1()),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (final c in kids)
          ChipButton(
            key: Key('progress-child-${c.id}'),
            label: displayName(c, s),
            on: c.id == selected?.id,
            onTap: () => setState(() => _progressChild = c.id),
            leading: _Avatar(animal: c.animal, size: 32, light: c.id == selected?.id),
            text: NameText('{name}', name: displayName(c, s)),
          ),
      ]),
      const SizedBox(height: 20),
      if (selected != null) _ChildProgress(key: ValueKey('progress-${selected.id}'), child: selected, state: this),
    ]);
  }

  // --- 12 · Settings ----------------------------------------------------------

  Widget _settings(bool tablet) {
    final st = widget.settings;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.t('settings.title'), style: Txt.h1()),
      const SizedBox(height: 6),
      Text(s.t('settings.sub'), style: Txt.lead()),
      const SizedBox(height: 18),
      CardBox(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _SetLine(
            label: s.t('settings.lang'),
            help: s.t('settings.langHelp'),
            trailing: _ParentLanguage(
              strings: s,
              current: st.parentLanguage ?? s.lang,
              onPick: (code) => widget.onSettings(st.copyWith(parentLanguage: code)),
            ),
          ),
          _SetLine(
            label: s.t('settings.sfx'),
            trailing: LioraSlider(
              key: const Key('settings-sfx'),
              label: s.t('settings.sfx'),
              value: st.sfxVolume,
              width: tablet ? Metrics.sliderWidthTablet : Metrics.sliderWidthPhone,
              onChanged: (v) => widget.onSettings(widget.settings.copyWith(sfxVolume: v)),
            ),
          ),
          _SetLine(
            label: s.t('settings.music'),
            trailing: LioraSlider(
              key: const Key('settings-music'),
              label: s.t('settings.music'),
              value: st.musicVolume,
              width: tablet ? Metrics.sliderWidthTablet : Metrics.sliderWidthPhone,
              onChanged: (v) => widget.onSettings(widget.settings.copyWith(musicVolume: v)),
            ),
          ),
          _SetLine(
            label: s.t('settings.rest'),
            help: s.t('settings.restHelp'),
            trailing: PillTag(text: s.t('settings.restValue'), icon: LioraIconName.moon),
            last: true,
          ),
        ]),
      ),
    ]);
  }
}

/// Lessons, stickers and the 7-day count of one child (screen 11).
class _ChildProgress extends StatefulWidget {
  const _ChildProgress({super.key, required this.child, required this.state});
  final ChildProfile child;
  final _ParentAreaState state;

  @override
  State<_ChildProgress> createState() => _ChildProgressState();
}

class _ProgressData {
  _ProgressData(this.lesson, this.home, this.week, this.stickers, this.month);
  final ClassProgress lesson;
  final HomeState home;
  final int week;
  final StickerMonth stickers;
  final DateTime month;
}

class _ChildProgressState extends State<_ChildProgress> {
  _ProgressData? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final w = widget.state.widget;
    final id = widget.child.id;
    final now = w.clock.now();
    final local = now.toLocal();
    final d = _ProgressData(
      await w.play.progress(id),
      await w.play.homeState(id),
      await w.play.classesLast7Days(id, now),
      await w.play.stickers(id, local.year, local.month),
      DateTime(local.year, local.month),
    );
    if (mounted) setState(() => _data = d);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final tablet = isTabletSize(MediaQuery.sizeOf(context));
    final d = _data;
    if (d == null) return const SizedBox.shrink();
    final name = displayName(widget.child, s);
    if (d.lesson.classesDone == 0) {
      return CardBox(
        float: true,
        sheet: true,
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 24),
        child: Column(children: [
          _Avatar(animal: widget.child.animal, size: 96),
          const SizedBox(height: 12),
          NameText(s.t('progress.emptyTitle'), name: name, style: Txt.h2(), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(s.t('progress.emptyBody'), style: Txt.lead(), textAlign: TextAlign.center),
        ]),
      );
    }
    final l = d.lesson;
    final status = s.t('progress.met', {'done': l.classesDone, 'total': l.classesNeeded});
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CardBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [
            Text(s.t('progress.lessons'), style: Txt.h2()),
            if (d.home case Resting(:final until))
              PillTag(text: s.t('progress.next', {'min': minutesLeft(until, widget.state.widget.clock.now())}), icon: LioraIconName.moon),
          ]),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox.square(
              dimension: 44,
              child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: LioraTokens.learnRed)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('progress.lesson0'), style: Txt.body()),
                const SizedBox(height: 8),
                _Bar(value: l.classesNeeded == 0 ? 0 : l.classesDone / l.classesNeeded),
                const SizedBox(height: 6),
                Semantics(
                  key: Key('progress-status-${l.lessonId}'),
                  container: true,
                  label: status,
                  child: ExcludeSemantics(child: PillTag(text: status, icon: LioraIconName.play, mint: true)),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Text(s.t('progress.onlyL0'), style: Txt.small()),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Pill(
              label: s.t('progress.change'),
              kind: PillKind.soft,
              small: true,
              icon: LioraIconName.edit,
              onTap: () {
                widget.state._tab(ParentTab.profiles);
                widget.state.setState(() => widget.state._editing = widget.child.id);
              },
            ),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      CardBox(child: _Calendar(month: d.month, days: d.stickers.days, title: s.t('progress.calendar', {'month': s.month(d.month.month)}), tablet: tablet)),
      const SizedBox(height: 16),
      CardBox(
        child: Row(children: [
          Expanded(child: Text(s.t('progress.week'), style: Txt.h2())),
          Text('${d.week}', style: LioraFonts.displayStyle(size: 28, color: LioraTokens.purple500)),
        ]),
      ),
    ]);
  }
}

/// A month of days; a sticker on each day with a finished class.
class _Calendar extends StatelessWidget {
  const _Calendar({required this.month, required this.days, required this.title, required this.tablet});
  final DateTime month;
  final Set<int> days;
  final String title;
  final bool tablet;

  @override
  Widget build(BuildContext context) {
    final count = DateTime(month.year, month.month + 1, 0).day;
    final lead = DateTime(month.year, month.month, 1).weekday - 1; // Monday first
    final cells = <Widget>[
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var d = 1; d <= count; d++)
        DecoratedBox(
          decoration: BoxDecoration(
            color: days.contains(d) ? LioraTokens.surfaceTint : LioraTokens.surfaceTintSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Stack(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(5, 2, 5, 2),
              child: Text('$d', style: LioraFonts.bodyStyle(size: 11, weight: FontWeight.w800, color: LioraTokens.inkSoft)),
            ),
            if (days.contains(d))
              Positioned(
                right: 3,
                bottom: 3,
                width: tablet ? 22 : 18,
                height: tablet ? 22 : 18,
                child: const DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: LioraTokens.sun400)),
              ),
          ]),
        ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Txt.h2()),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, c) {
        const gap = 6.0;
        final w = (c.maxWidth - gap * 6) / 7;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final cell in cells) SizedBox(width: w, height: tablet ? 40 : 36, child: cell),
        ]);
      }),
    ]);
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(LioraTokens.radiusPill),
        child: SizedBox(
          height: 14,
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: LioraTokens.purple100),
            FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: value.clamp(0.0, 1.0),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [LioraTokens.purple500, LioraTokens.sky500]),
                  borderRadius: BorderRadius.all(Radius.circular(LioraTokens.radiusPill)),
                ),
              ),
            ),
          ]),
        ),
      );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.animal, required this.size, this.light = false});
  final Animal animal;
  final double size;
  final bool light;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: light ? LioraTokens.surface.withValues(alpha: 0.3) : LioraTokens.purple100,
          ),
          child: Padding(padding: EdgeInsets.all(size * 0.08), child: AnimalHead(animal)),
        ),
      );
}

class _Tab extends StatelessWidget {
  const _Tab({super.key, required this.label, required this.icon, required this.on, required this.tablet, required this.onTap});
  final String label;
  final LioraIconName icon;
  final bool on;
  final bool tablet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = on ? (tablet ? LioraTokens.purple500 : LioraTokens.purple700) : LioraTokens.inkSoft;
    final style = LioraFonts.bodyStyle(size: tablet ? LioraTokens.fsBody : 12, weight: FontWeight.w800, color: fg);
    return Tappable(
      label: label,
      selected: on,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: tablet ? Metrics.tabHeightTablet : Metrics.tabHeightPhone, minWidth: 48),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: on ? (tablet ? LioraTokens.surface : LioraTokens.purple100) : null,
            borderRadius: BorderRadius.circular(LioraTokens.radiusPill),
            boxShadow: on && tablet ? LioraTokens.shadowCard : null,
          ),
          child: tablet
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(children: [
                    LioraIcon(icon, color: fg),
                    const SizedBox(width: 12),
                    Flexible(child: Text(label, style: style)),
                  ]),
                )
              : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  LioraIcon(icon, color: fg),
                  const SizedBox(height: 4),
                  Text(label, style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
        ),
      ),
    );
  }
}

/// `.setline`: one settings row.
class _SetLine extends StatelessWidget {
  const _SetLine({required this.label, required this.trailing, this.help, this.last = false});
  final String label;
  final String? help;
  final Widget trailing;
  final bool last;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          border: last ? null : const Border(bottom: BorderSide(color: LioraTokens.surfaceTint, width: 4)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 8,
              spacing: 16,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(label, style: LioraFonts.bodyStyle(size: LioraTokens.fsBody, weight: FontWeight.w800)),
                    if (help != null)
                      Text(help!, style: LioraFonts.bodyStyle(size: 14, weight: FontWeight.w500, color: LioraTokens.inkSoft)),
                  ]),
                ),
                trailing,
              ],
            ),
          ),
        ),
      );
}

class _ParentLanguage extends StatefulWidget {
  const _ParentLanguage({required this.strings, required this.current, required this.onPick});
  final Strings strings;
  final String current;
  final ValueChanged<String> onPick;

  @override
  State<_ParentLanguage> createState() => _ParentLanguageState();
}

class _ParentLanguageState extends State<_ParentLanguage> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
      ChipButton(
        key: const Key('settings-parent-lang'),
        label: '${s.t('settings.lang')}: ${s.langName(widget.current)}',
        text: Text(s.langName(widget.current)),
        on: false,
        trailing: const LioraIcon(LioraIconName.caret, color: LioraTokens.inkSoft, size: 22),
        onTap: () => setState(() => _open = !_open),
      ),
      if (_open)
        for (final code in v6Languages)
          if (code != widget.current)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ChipButton(
                key: Key('settings-parent-lang-$code'),
                label: s.langName(code),
                on: false,
                onTap: () {
                  setState(() => _open = false);
                  widget.onPick(code);
                },
              ),
            ),
    ]);
  }
}

/// A thick purple slider (`.slider`), 48 tall to touch. Reports its value;
/// a tap or a drag sets it, and the value is saved when the finger lifts.
class LioraSlider extends StatefulWidget {
  const LioraSlider({super.key, required this.label, required this.value, required this.width, required this.onChanged});
  final String label;
  final double value;
  final double width;
  final ValueChanged<double> onChanged;

  @override
  State<LioraSlider> createState() => _LioraSliderState();
}

class _LioraSliderState extends State<LioraSlider> {
  double? _drag;

  double get _v => (_drag ?? widget.value).clamp(0.0, 1.0);

  double _at(double dx) => (dx / widget.width).clamp(0.0, 1.0);

  String _pct(double v) => '${(v * 100).round()}%';

  void _commit(double v) {
    setState(() => _drag = null);
    widget.onChanged((v * 100).round() / 100);
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    const step = 0.1;
    return Semantics(
      container: true,
      slider: true,
      label: widget.label,
      value: _pct(v),
      increasedValue: _pct((v + step).clamp(0.0, 1.0)),
      decreasedValue: _pct((v - step).clamp(0.0, 1.0)),
      onIncrease: () => _commit((v + step).clamp(0.0, 1.0)),
      onDecrease: () => _commit((v - step).clamp(0.0, 1.0)),
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _commit(_at(d.localPosition.dx)),
          onHorizontalDragUpdate: (d) => setState(() => _drag = _at(d.localPosition.dx)),
          onHorizontalDragEnd: (_) => _commit(_v),
          child: SizedBox(
            width: widget.width,
            height: Metrics.pillSmallHeight,
            child: CustomPaint(painter: _SliderPainter(v)),
          ),
        ),
      ),
    );
  }
}

class _SliderPainter extends CustomPainter {
  _SliderPainter(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    const h = Metrics.sliderTrack;
    final track = RRect.fromRectAndRadius(Rect.fromLTWH(0, cy - h / 2, size.width, h), const Radius.circular(h / 2));
    canvas.drawRRect(track, Paint()..color = LioraTokens.purple100);
    final fill = Rect.fromLTWH(0, cy - h / 2, size.width * v, h);
    if (fill.width > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(fill, const Radius.circular(h / 2)),
        Paint()..shader = const LinearGradient(colors: [LioraTokens.purple500, LioraTokens.sky500]).createShader(fill),
      );
    }
    final c = Offset(size.width * v, cy);
    const r = Metrics.sliderThumb / 2;
    for (final s in LioraTokens.shadowCard) {
      canvas.drawCircle(c + s.offset * 0.3, r, s.toPaint());
    }
    canvas.drawCircle(c, r, Paint()..color = LioraTokens.surface);
    canvas.drawCircle(
        c,
        r - LioraTokens.brush / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = LioraTokens.brush
          ..color = LioraTokens.purple500);
  }

  @override
  bool shouldRepaint(_SliderPainter old) => old.v != v;
}
