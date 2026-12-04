// Shared helpers for the v8 tests (LIO-92): preview v8 on LIO-77,
// `v8-design` on LIO-85. Builds on v6.dart.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'v6.dart';

/// Y3: the screen test that test/profiles/birthday_years_test.dart runs again
/// in a separate `flutter test` with TZ=America/Sao_Paulo.
const y3PlainName = 'Y3 screen: year list at 31 Dec 23:30 local starts at that year';
const y3EnvFlag = 'LIORA_Y3_FIXED_TZ';

/// Sets `profiles.<id>.ageNoteSeen` in a v2Doc. Children not in [flags] keep
/// no field at all (a missing field reads as false).
Map<String, dynamic> withAgeNoteSeen(Map<String, dynamic> doc, Map<String, bool> flags) {
  final profiles = doc['profiles'] as Map<String, dynamic>;
  flags.forEach((id, seen) => (profiles[id] as Map<String, dynamic>)['ageNoteSeen'] = seen);
  return doc;
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await settle(tester);
}

/// Picks a full birthday with the shared BirthdayField (Add child and Edit).
Future<void> pickBirthday(WidgetTester tester, int d, int m, int y) async {
  await pickBirthdayPart(tester, 'day', d);
  await pickBirthdayPart(tester, 'month', m);
  await pickBirthdayPart(tester, 'year', y);
}

/// Opens one birthday list (`day`, `month` or `year`) and picks [value].
Future<void> pickBirthdayPart(WidgetTester tester, String part, int value) async {
  await tapKey(tester, 'birthday-$part');
  final o = find.byKey(Key('birthday-$part-$value'));
  await tester.ensureVisible(o);
  await tester.tap(o);
  await settle(tester);
}
