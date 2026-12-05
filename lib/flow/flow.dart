// Which screen comes next, from saved state only (ADR-003 §2). Pure Dart.
import '../profiles/child_profile.dart';

/// The parent account step (screen 2). Phase 1 store builds bind
/// [UnavailableAccountSetup]; internal test builds bind the dev stub from
/// `lib/dev/`, which only `lib/main_dev.dart` imports.
abstract interface class AccountSetup {
  Future<SetupResult> start();
}

/// The voice pack download for a play language (screen 4, phase 2).
abstract interface class VoicePackInstaller {
  Future<SetupResult> install(String lang);
}

class SetupResult {
  SetupResult.ok({this.via}) : ok = true;
  SetupResult.unavailable()
      : ok = false,
        via = null;

  final bool ok;

  /// How it was done. Saved as `settings.setup.accountVia`.
  final String? via;
}

/// No account backend in phase 1: Welcome stops on its offline state.
class UnavailableAccountSetup implements AccountSetup {
  const UnavailableAccountSetup();
  @override
  Future<SetupResult> start() async => SetupResult.unavailable();
}

enum RouteName { welcome, accountSetup, addChild, voicePack, picker, home, lesson, gate, parentArea }

/// Parent area tabs. `account` is phase 2.
enum ParentTab { profiles, progress, settings }

class AppRoute {
  const AppRoute(this.name, {this.childId, this.tab});
  final RouteName name;
  final String? childId;
  final ParentTab? tab;

  @override
  bool operator ==(Object other) =>
      other is AppRoute && other.name == name && other.childId == childId && other.tab == tab;

  @override
  int get hashCode => Object.hash(name, childId, tab);

  @override
  String toString() => 'AppRoute(${name.name}${childId == null ? '' : ' $childId'}${tab == null ? '' : ' ${tab!.name}'})';
}

/// What the flow decides from.
class AppState {
  const AppState({
    required this.parentLanguage,
    required this.accountDone,
    required this.children,
  });

  final String? parentLanguage;
  final bool accountDone;

  /// Live children with their details (no migrated profile waiting).
  final List<ChildProfile> children;
}

class AppFlow {
  const AppFlow();

  /// Where the app opens.
  AppRoute initial(AppState s) {
    if (s.parentLanguage == null || !s.accountDone) return const AppRoute(RouteName.welcome);
    return play(s);
  }

  /// After [from] is done.
  AppRoute next(AppState s, AppRoute from) => switch (from.name) {
        RouteName.welcome || RouteName.accountSetup =>
          s.children.isEmpty ? const AppRoute(RouteName.addChild) : play(s),
        // Screen 4 (voice pack) is phase 2: the clips ship in the app for now.
        RouteName.addChild || RouteName.voicePack => play(s),
        RouteName.picker => AppRoute(RouteName.home, childId: from.childId),
        RouteName.gate => const AppRoute(RouteName.parentArea, tab: ParentTab.profiles),
        _ => play(s),
      };

  /// Back to play: the picker with 2–10 children, the home with one, Add
  /// child with none.
  AppRoute play(AppState s) => switch (s.children.length) {
        0 => const AppRoute(RouteName.addChild),
        1 => AppRoute(RouteName.home, childId: s.children.single.id),
        _ => const AppRoute(RouteName.picker),
      };
}
