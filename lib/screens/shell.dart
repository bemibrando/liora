// The app root of the v6 screens (contract v6 "screens"): picks the screen
// from saved state with AppFlow (ADR-003 §2), plays the clips and keeps every
// change in the profile store. One page at a time; the system back button
// never reaches a screen that would get around the parental gate (N13).
import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../art/animals.dart';
import '../engine/assets.dart';
import '../flow/flow.dart';
import '../gate/gate.dart';
import '../play/play.dart';
import '../profiles/age.dart';
import '../profiles/child_profile.dart';
import '../profiles/profile_store.dart';
import '../progress/progress_service.dart';
import '../theme/fonts.dart';
import '../theme/metrics.dart';
import '../theme/tokens.dart';
import 'child_form.dart';
import 'child_screens.dart';
import 'clip_out.dart';
import 'gate_screen.dart';
import 'parent_area.dart';
import 'strings.dart';
import 'ui_kit.dart';
import 'welcome_screen.dart';

class LioraShell extends StatefulWidget {
  const LioraShell({
    super.key,
    required this.store,
    required this.clock,
    required this.accountSetup,
    required this.voicePacks,
    required this.clips,
    required this.assets,
    required this.deviceLanguage,
    required this.random,
    required this.lessonBuilder,
  });

  final ProfileStore store;
  final Clock clock;
  final AccountSetup accountSetup;

  /// Screen 4 is phase 2: the clips ship in the app for now, so this is not
  /// called yet.
  final VoicePackInstaller voicePacks;
  final ClipOut clips;
  final AssetReader assets;
  final String deviceLanguage;
  final Random random;
  final Widget Function(BuildContext context, String childId) lessonBuilder;

  @override
  State<LioraShell> createState() => _LioraShellState();
}

enum _View { loading, welcome, offline, addChild, picker, home, lesson, gate, parentArea }

class _LioraShellState extends State<LioraShell> {
  static const _flow = AppFlow();

  final _strings = <String, Strings>{};
  final _gateWords = <String, GateWords>{};
  AppSettings _settings = const AppSettings();
  List<ChildProfile> _children = const [];
  ChildProfile? _waiting;
  late final StoreChildPlay _play = StoreChildPlay(widget.store, clock: widget.clock);

  _View _view = _View.loading;
  String? _childId;
  bool _addFromParent = false;
  ParentTab _tab = ParentTab.profiles;
  bool _busy = false;
  int _page = 0;

  /// Where the gate's house goes back to.
  _View _gateFrom = _View.home;

  String get _device => supportedLanguage(widget.deviceLanguage);
  String get _parentLang => _settings.parentLanguage ?? _device;
  Strings get _ps => _strings[_parentLang] ?? _strings[_device]!;
  DateTime get _today => widget.clock.now().toLocal();

  AppState get _state => AppState(
        parentLanguage: _settings.parentLanguage,
        accountDone: _settings.accountDone,
        children: _children,
      );

  ChildProfile? _child(String? id) {
    for (final c in _children) {
      if (c.id == id) return c;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    for (final l in v6Languages) {
      _strings[l] = await Strings.load(l, widget.assets);
      _gateWords[l] = await GateWords.load(l, widget.assets);
    }
    await _reload();
    if (!mounted) return;
    _go(_flow.initial(_state));
  }

  Future<void> _reload() async {
    final store = widget.store;
    _settings = await store.settings();
    _children = await store.list();
    _waiting = store is JsonFileProfileStore ? await store.waitingForDetails() : null;
  }

  // --- voice ------------------------------------------------------------------

  /// One clip at a time: a new one stops the one playing.
  Future<void> _say(String id, String lang) async {
    await widget.clips.stop();
    await widget.clips.play(id, lang: lang);
  }

  // --- navigation -------------------------------------------------------------

  void _go(AppRoute r) {
    switch (r.name) {
      case RouteName.welcome || RouteName.accountSetup:
        _show(_View.welcome);
        unawaited(_say('welcome.intro', _device));
      case RouteName.addChild || RouteName.voicePack:
        _addFromParent = false;
        _show(_View.addChild);
      case RouteName.picker:
        _show(_View.picker);
        unawaited(_say('picker.who', _parentLang));
      case RouteName.home:
        _show(_View.home, childId: r.childId);
      case RouteName.lesson:
        _show(_View.lesson, childId: r.childId);
      case RouteName.gate:
        _openGate();
      case RouteName.parentArea:
        _tab = r.tab ?? ParentTab.profiles;
        _show(_View.parentArea);
    }
  }

  void _show(_View v, {String? childId}) {
    if (!mounted) return;
    setState(() {
      _view = v;
      if (childId != null) _childId = childId;
      _page++;
    });
  }

  void _backToPlay() {
    unawaited(widget.clips.stop());
    _go(_flow.play(_state));
  }

  /// The system back button.
  void _onBack() {
    switch (_view) {
      case _View.lesson:
        _show(_View.home, childId: _childId);
      case _View.gate:
        _gateHouse();
      case _View.parentArea:
        _backToPlay();
      case _View.addChild when _addFromParent:
        _go(const AppRoute(RouteName.parentArea, tab: ParentTab.profiles));
      default:
        break;
    }
  }

  bool get _isRoot => switch (_view) {
        _View.lesson || _View.gate || _View.parentArea => false,
        _View.addChild => !_addFromParent,
        _ => true,
      };

  // --- 1 · Welcome --------------------------------------------------------------

  Future<void> _chooseLanguage(String code) async {
    if (_busy) return;
    _busy = true;
    _settings = _settings.copyWith(parentLanguage: code);
    await widget.store.saveSettings(_settings);
    setState(() {});
    await _say('welcome.say.${langId(code)}', code);
    await _setUp();
    _busy = false;
    if (mounted) setState(() {});
  }

  Future<void> _setUp() async {
    final r = await widget.accountSetup.start();
    if (!mounted) return;
    if (!r.ok) {
      _show(_View.offline);
      unawaited(_say('welcome.offline', _parentLang));
      return;
    }
    _settings = _settings.copyWith(accountDone: true, accountVia: r.via);
    await widget.store.saveSettings(_settings);
    await _reload();
    if (!mounted) return;
    _go(_flow.next(_state, const AppRoute(RouteName.accountSetup)));
  }

  Future<void> _tryAgain() async {
    if (_busy) return;
    _busy = true;
    setState(() {});
    await widget.clips.stop();
    await _setUp();
    _busy = false;
    if (mounted) setState(() {});
  }

  // --- 3 · Add child ------------------------------------------------------------

  Future<void> _addChild(ChildDetails d) async {
    if (_busy) return;
    _busy = true;
    final seen = _addFromParent ? false : (_waiting?.ageNoteSeen ?? false);
    try {
      await widget.store.add(NewChild(
        animal: d.animal,
        nickname: d.nickname,
        birthday: d.birthday,
        playLanguage: d.playLanguage,
        ageNoteSeen: ageNoteSeenAfterSave(before: seen, saved: d.birthday, today: _today),
      ));
    } on ProfileLimitReached {
      // The button is off at 10; nothing to add.
    }
    await _reload();
    _busy = false;
    if (!mounted) return;
    if (_addFromParent) {
      _addFromParent = false;
      _go(const AppRoute(RouteName.parentArea, tab: ParentTab.profiles));
    } else {
      _go(_flow.next(_state, const AppRoute(RouteName.addChild)));
    }
  }

  void _sayAnimal(Animal a) => unawaited(_say('animal.${a.name}', _parentLang));

  // --- 5 · Picker ---------------------------------------------------------------

  Future<void> _pick(ChildProfile c) async {
    if (_busy) return;
    _busy = true;
    final page = _page;
    await _say('animal.${c.animal.name}', c.playLanguage);
    _busy = false;
    if (mounted && page == _page) _go(_flow.next(_state, AppRoute(RouteName.picker, childId: c.id)));
  }

  // --- 6 · Home -----------------------------------------------------------------

  Future<void> _start6(ChildProfile c) async {
    if (_busy) return;
    _busy = true;
    final page = _page;
    await _say('home.start', c.playLanguage);
    _busy = false;
    if (mounted && page == _page) _go(AppRoute(RouteName.lesson, childId: c.id));
  }

  Future<void> _restTap(ChildProfile c) async {
    await _say('home.rest', c.playLanguage);
    await widget.clips.play('sfx.sleepy', lang: c.playLanguage);
  }

  // --- 9 · Gate -----------------------------------------------------------------

  /// The band and language of whoever may be holding the phone: the child of
  /// the home, or the youngest child on the picker.
  (AgeBand, String) get _gateChild {
    final c = _gateFrom == _View.home ? _child(_childId) : null;
    if (c != null) return (ageBandFor(c.birthday, _today), c.playLanguage);
    return (sharedBand(_children, _today), _parentLang);
  }

  void _openGate() {
    _gateFrom = _view == _View.picker ? _View.picker : _View.home;
    _show(_View.gate);
    unawaited(_say('gate.caption', _gateChild.$2));
  }

  void _gateHouse() {
    final lang = _gateChild.$2;
    _show(_gateFrom, childId: _childId);
    unawaited(_say('home.back', lang).then((_) {
      if (mounted && _view == _View.picker) unawaited(_say('picker.who', _parentLang));
    }));
  }

  void _gateOpened() {
    unawaited(widget.clips.stop());
    _go(const AppRoute(RouteName.parentArea, tab: ParentTab.profiles));
  }

  // --- 10–12 · Parent area ------------------------------------------------------

  Future<void> _saveSettings(AppSettings a) async {
    _settings = a;
    await widget.store.saveSettings(a);
    if (mounted) setState(() {});
  }

  Future<void> _changed() async {
    await _reload();
    if (mounted) setState(() {});
  }

  // --- build --------------------------------------------------------------------

  Widget _screen(BuildContext context) {
    if (_view == _View.loading) return const ColoredBox(color: LioraTokens.surfaceCalm);
    final s = _ps;
    switch (_view) {
      case _View.loading:
        return const SizedBox.shrink();
      case _View.welcome:
        return WelcomeScreen(strings: s, onLanguage: _chooseLanguage);
      case _View.offline:
        return OfflineScreen(strings: s, onTryAgain: _busy ? null : _tryAgain);
      case _View.addChild:
        final tablet = isTabletSize(MediaQuery.sizeOf(context));
        return SetupPage(
          band: tablet ? 190 : 250,
          cardTop: tablet ? 96 : 170,
          maxWidth: tablet ? Metrics.addChildMaxWidthTablet : Metrics.addChildMaxWidthPhone,
          hero: const Lion(),
          heroWidth: tablet ? 96 : 84,
          cardPadding: tablet ? const EdgeInsets.symmetric(vertical: 32, horizontal: 36) : const EdgeInsets.symmetric(vertical: 26, horizontal: 22),
          above: _addFromParent
              ? Pill(
                  key: const Key('addchild-back'),
                  label: s.t('action.back'),
                  kind: PillKind.soft,
                  small: true,
                  icon: null,
                  onTap: _onBack,
                )
              : null,
          inner: ChildForm(
            key: ValueKey('add-$_page'),
            mode: ChildFormMode.add,
            strings: s,
            today: _today,
            storedAgeNoteSeen: _addFromParent ? false : (_waiting?.ageNoteSeen ?? false),
            initial: _addFromParent ? null : _waiting,
            onAnimalTap: _sayAnimal,
            onSubmit: _addChild,
          ),
        );
      case _View.picker:
        return PickerScreen(
          children: _children,
          band: sharedBand(_children, _today),
          strings: s,
          onSpeaker: () => unawaited(_say('picker.who', _parentLang)),
          onChild: _pick,
          onParent: _openGate,
        );
      case _View.home:
        final c = _child(_childId);
        if (c == null) return const SizedBox.shrink();
        return HomeScreen(
          key: ValueKey('home-${c.id}-$_page'),
          child: c,
          play: _play,
          clock: widget.clock,
          parentStrings: s,
          onReady: () => unawaited(_say('home.invite', c.playLanguage)),
          onStart: () => _start6(c),
          onRestTap: () => unawaited(_restTap(c)),
          onParent: _openGate,
        );
      case _View.lesson:
        final id = _childId;
        if (id == null) return const SizedBox.shrink();
        return KeyedSubtree(key: ValueKey('lesson-$id-$_page'), child: widget.lessonBuilder(context, id));
      case _View.gate:
        final (band, _) = _gateChild;
        return GateScreen(
          key: ValueKey('gate-$_page'),
          words: _gateWords[_parentLang]!,
          random: widget.random,
          strings: s,
          band: band,
          onOpened: _gateOpened,
          onHouse: _gateHouse,
        );
      case _View.parentArea:
        return ParentArea(
          key: ValueKey('pa-$_parentLang'),
          strings: s,
          tab: _tab,
          children: _children,
          settings: _settings,
          store: widget.store,
          play: _play,
          clock: widget.clock,
          onTab: (t) => setState(() => _tab = t),
          onBackToPlay: _backToPlay,
          onAddChild: () {
            _addFromParent = true;
            _show(_View.addChild);
          },
          onChanged: _changed,
          onSettings: _saveSettings,
          onAnimalTap: _sayAnimal,
        );
    }
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
        title: 'Liora',
        color: LioraTokens.purple500,
        debugShowCheckedModeBanner: false,
        textStyle: LioraFonts.bodyStyle(size: LioraTokens.fsBody),
        pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
            PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
        home: Builder(
          builder: (context) => PopScope(
            canPop: _isRoot,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _onBack();
            },
            child: _screen(context),
          ),
        ),
      );
}
