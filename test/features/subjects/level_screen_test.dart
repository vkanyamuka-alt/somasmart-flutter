import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:somasmart_flutter/core/theme/app_theme.dart';
import 'package:somasmart_flutter/core/theme/theme_provider.dart';
import 'package:somasmart_flutter/features/account/presentation/controllers/account_controller.dart';
import 'package:somasmart_flutter/features/settings/presentation/controllers/settings_controller.dart';
import 'package:somasmart_flutter/features/subjects/domain/models/subject_model.dart';
import 'package:somasmart_flutter/features/subjects/presentation/controllers/subjects_controller.dart';
import 'package:somasmart_flutter/features/subjects/presentation/screens/level_screen.dart';

Future<void> _loadDeviceLikeFont() async {
  for (final path in ['C:/Windows/Fonts/segoeui.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', '/System/Library/Fonts/Supplemental/Arial.ttf']) {
    final file = File(path);
    if (!file.existsSync()) continue;
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)))).load();
    return;
  }
}

void main() {
  late SharedPreferences prefs;
  late ProviderContainer container;

  setUpAll(_loadDeviceLikeFont);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  // The level screens inside the app's routes, starting at [location].
  Future<void> pump(WidgetTester tester, String location, {double width = 390, String lang = 'sw', List<SubjectModel>? subjects}) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      languageProvider.overrideWith((ref) => _Lang(lang)),
      userProfileProvider.overrideWith(() => _Profile()),
      if (subjects != null) subjectsListProvider.overrideWith((ref) async => subjects),
    ]);
    addTearDown(container.dispose);
    final router = GoRouter(initialLocation: location, routes: [
      GoRoute(path: '/subjects', builder: (c, s) => LevelScreen(level: s.uri.queryParameters['level'] ?? 'o-level')),
      GoRoute(
        path: '/subjects/:level/:choice',
        builder: (c, s) => LevelScreen(level: s.pathParameters['level']!, choice: s.pathParameters['choice']),
      ),
      GoRoute(path: '/subjects/:id', builder: (c, s) => Scaffold(body: Text('subject ${s.pathParameters['id']}'))),
    ]);
    final theme = AppTheme.lightTheme;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
        routerConfig: router,
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('O-Level shows four form cards, names only, in English even when the app is in Swahili', (tester) async {
    await pump(tester, '/subjects?level=o-level');
    for (final f in [1, 2, 3, 4]) {
      expect(find.text('Form $f'), findsOneWidget);
    }
    expect(find.textContaining('subjects'), findsNothing, reason: 'no counts on form cards');
    expect(find.textContaining('lesson'), findsNothing);
    expect(find.text('Mathematics'), findsNothing, reason: 'subjects are on the form screen');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a form opens its own screen with its subjects, two to a row, and Back returns to the forms', (tester) async {
    await pump(tester, '/subjects?level=o-level');
    await tester.tap(find.text('Form 1'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Form 1'), findsOneWidget, reason: 'the form is its own screen');
    expect(find.text('Form 2'), findsNothing);
    expect(find.text('Mathematics'), findsOneWidget);
    expect(find.text('Hisabati'), findsNothing, reason: 'learning screens are in English');
    expect(find.text('Coming soon'), findsNothing, reason: 'subject cards carry a name only');
    final maths = tester.getRect(find.text('Mathematics'));
    final physics = tester.getRect(find.text('Physics'));
    expect((maths.top - physics.top).abs(), lessThan(2), reason: 'two subjects share a row on a phone');

    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
    expect(container.read(selectedFormLevelProvider), 1, reason: 'the subject page reads the chosen form');
    expect(find.text('subject 4'), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Form 3'), findsOneWidget, reason: 'Back returns to the form cards');
    expect(tester.takeException(), isNull);
  });

  testWidgets('A-Level streams open with the same subjects as the web', (tester) async {
    await pump(tester, '/subjects?level=a-level', lang: 'en');
    expect(find.text('Science'), findsOneWidget);
    expect(find.text('Arts & Business'), findsOneWidget);

    await tester.tap(find.text('Arts & Business'));
    await tester.pumpAndSettle();
    for (final name in ['History', 'Economics', 'Commerce', 'English Language', 'Kiswahili', 'Geography']) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    await tester.tap(find.text('Economics'));
    await tester.pumpAndSettle();
    expect(container.read(selectedFormLevelProvider), 5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide screens show 3 subjects to a row in a readable width', (tester) async {
    await pump(tester, '/subjects/o-level/2', width: 1600);
    final a = tester.getRect(find.text('Mathematics'));
    final c = tester.getRect(find.text('Chemistry'));
    final d = tester.getRect(find.text('Biology'));
    expect((a.top - c.top).abs(), lessThan(2), reason: 'three to a row');
    expect(d.top, greaterThan(a.bottom), reason: 'the fourth subject starts the next row');
    expect(c.right - a.left, lessThan(960), reason: 'the grid does not stretch edge to edge');
    expect(tester.takeException(), isNull);
  });

  // The admin's catalogue (subjects table since 20261209120000_subjects_in_database).
  List<SubjectModel> catalog() => [
        {'id': '8b5e28a5-d8cf-4351-a982-1df3e0cf5581', 'name_en': 'Mathematics', 'name_sw': 'Mathematics', 'slug': 'mathematics',
         'form_levels': [1, 2, 3, 4, 5, 6], 'groups': ['science'], 'topics': {}, 'is_active': true, 'sort_order': 10},
        {'id': 'c4a631bf-9d0a-42c2-8411-9f9361ad22f0', 'name_en': 'Physics (new name)', 'name_sw': 'Physics (new name)', 'slug': 'physics',
         'form_levels': [1, 2, 3, 4, 5, 6], 'groups': ['science'], 'topics': {}, 'is_active': true, 'sort_order': 20},
        {'id': '58d0421e-1f7c-473d-bd83-aa1e8f25b290', 'name_en': 'Biology', 'name_sw': 'Biology', 'slug': 'biology',
         'form_levels': [1, 2, 3, 4, 5, 6], 'groups': ['science'], 'topics': {}, 'is_active': false, 'sort_order': 40},
        {'id': 'aaaaaaaa-0000-4000-8000-000000000001', 'name_en': 'Historia ya Tanzania na maadili', 'name_sw': 'Historia ya Tanzania na maadili',
         'slug': null, 'form_levels': [1, 2, 3, 4], 'groups': [], 'topics': {}, 'is_active': true, 'sort_order': 15},
        {'id': 'b1f0c0de-0000-4000-8000-00000000000a', 'name_en': 'Economics', 'name_sw': 'Economics', 'slug': 'economics',
         'form_levels': [5, 6], 'groups': ['arts'], 'topics': {}, 'is_active': true, 'sort_order': 100},
      ].map(SubjectModel.fromMap).toList();

  testWidgets("forms list the admin's subjects: added, renamed, hidden, in menu order", (tester) async {
    await pump(tester, '/subjects/o-level/1', subjects: catalog());
    expect(find.text('Mathematics'), findsOneWidget);
    expect(find.text('Historia ya Tanzania na maadili'), findsOneWidget);
    expect(find.text('Physics (new name)'), findsOneWidget);
    expect(find.text('Biology'), findsNothing, reason: 'hidden by the admin');
    expect(find.text('Chemistry'), findsNothing, reason: 'not in the catalogue');
    final maths = tester.getCenter(find.text('Mathematics'));
    final added = tester.getCenter(find.text('Historia ya Tanzania na maadili'));
    final physics = tester.getCenter(find.text('Physics (new name)'));
    expect((maths.dy - added.dy).abs(), lessThan(2), reason: 'sort_order 15 sits beside Mathematics');
    expect(physics.dy, greaterThan(maths.dy + 20), reason: 'Physics (20) starts the next row');

    await tester.tap(find.text('Historia ya Tanzania na maadili'));
    await tester.pumpAndSettle();
    expect(find.text('subject aaaaaaaa-0000-4000-8000-000000000001'), findsOneWidget, reason: 'opens by database id');
    expect(tester.takeException(), isNull);
  });

  testWidgets("A-Level streams follow the subjects' groups", (tester) async {
    await pump(tester, '/subjects/a-level/arts', lang: 'en', subjects: catalog());
    expect(find.text('Economics'), findsOneWidget);
    expect(find.text('Mathematics'), findsNothing);
    expect(find.text('Historia ya Tanzania na maadili'), findsNothing, reason: 'O-Level only');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a stream with no subjects says so', (tester) async {
    await pump(tester, '/subjects/a-level/science', lang: 'en', subjects: [catalog().last]);
    expect(find.text('No subjects here yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _Lang extends StateNotifier<String> implements LanguageNotifier {
  _Lang(super.state);
  @override
  Future<void> setLanguage(String lang) async => state = lang;
}

class _Profile extends UserProfileNotifier {
  @override
  Future<UserProfile?> build() async => UserProfile(
        id: 'u',
        email: 'u@x.tz',
        fullName: 'Student',
        phone: '',
        role: 'student',
        subscriptionStatus: 'free',
        createdAt: DateTime.now().toUtc(),
      );
}
