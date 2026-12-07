// Runs the app's subject catalogue against STAGING: a subject the admin adds,
// renames, gives topics or hides reaches the student's menus and subject page
// after a reload (what Home and app resume do), without a new app version.
// Same check as the web repo's e2e/subjects-catalog.spec.js.
//
// Skipped unless QA_SECRETS_DIR points at the folder with stg_keys.json and
// qa_users.json (kept outside the repo):
//   QA_SECRETS_DIR=<folder> flutter test test/staging/subjects_catalog_staging_test.dart
//
// The subject is created with the service key and deleted at the end.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:somasmart_flutter/core/services/supabase_service.dart';
import 'package:somasmart_flutter/features/subjects/domain/models/subject_model.dart';
import 'package:somasmart_flutter/features/subjects/presentation/controllers/subjects_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const stagingUrl = 'https://eflfzxhyzjkdwbddrsha.supabase.co';

void main() {
  final dir = Platform.environment['QA_SECRETS_DIR'];
  final skip = dir == null ? 'QA_SECRETS_DIR not set (staging-only check)' : null;

  test('admin-added, renamed, re-topicked and hidden subjects reach the student', () async {
    expect(stagingUrl.contains('jgdsinabjhytasybgtix'), false, reason: 'never production');
    final keys = jsonDecode(File('$dir/stg_keys.json').readAsStringSync()) as List;
    String key(String name) => keys.firstWhere((k) => k['name'] == name)['api_key'] as String;
    final users = jsonDecode(File('$dir/qa_users.json').readAsStringSync()) as Map<String, dynamic>;
    final student = users['free_access'] as Map<String, dynamic>;

    final admin = SupabaseClient(stagingUrl, key('service_role'),
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    final asStudent = SupabaseClient(stagingUrl, key('anon'),
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    await asStudent.auth.signInWithPassword(email: student['email'] as String, password: student['password'] as String);

    final container = ProviderContainer(overrides: [supabaseClientProvider.overrideWithValue(asStudent)]);
    addTearDown(container.dispose);
    // What the app shows after Home opens or the app resumes.
    Future<List<SubjectModel>> reload() async {
      container.invalidate(subjectsListProvider);
      return container.read(subjectsListProvider.future);
    }

    final name = 'QA Historia ya Tanzania ${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    final created = await admin.from('subjects').insert({
      'name_en': name,
      'name_sw': name,
      'form_levels': [1, 2, 5, 6],
      'groups': ['arts'],
      'icon': 'book-open',
      'sort_order': 5,
      'is_active': true,
      'topics': {
        '1': ['Chimbuko la Taifa', 'Maadili ya Mtanzania'],
        '5': ['Uongozi'],
      },
    }).select('id').single();
    final id = created['id'] as String;
    try {
      // Added: on O-Level (first, sort_order 5) and A-Level Arts, not Science.
      var rows = await reload();
      expect(hasSubjectCatalog(rows), isTrue, reason: 'staging has the catalogue columns');
      expect(levelSubjects(rows, 'o-level').first.nameEn, name);
      expect(levelSubjects(rows, 'a-level', 'arts').map((s) => s.id), contains(id));
      expect(levelSubjects(rows, 'a-level', 'science').map((s) => s.id), isNot(contains(id)));
      expect(subjectTopics(findSubject(rows, id), 1).map((t) => t.en), ['Chimbuko la Taifa', 'Maadili ya Mtanzania']);
      expect(subjectTopics(findSubject(rows, id), 5).map((t) => t.sw), ['Uongozi'], reason: 'one name in both languages');
      // Hidden subjects on staging stay off the menus.
      for (final hidden in rows.where((s) => !s.isActive)) {
        expect(levelSubjects(rows, 'o-level').map((s) => s.id), isNot(contains(hidden.id)), reason: hidden.nameEn);
      }

      // Renamed, a topic renamed and one added.
      await admin.from('subjects').update({
        'name_en': '$name (renamed)',
        'name_sw': '$name (renamed)',
        'topics': {
          '1': ['Chimbuko la Taifa letu', 'Maadili ya Mtanzania', 'Haki na Wajibu'],
        },
      }).eq('id', id);
      rows = await reload();
      expect(findSubject(rows, id)?.nameEn, '$name (renamed)');
      expect(subjectTopics(findSubject(rows, id), 1).map((t) => t.en),
          ['Chimbuko la Taifa letu', 'Maadili ya Mtanzania', 'Haki na Wajibu']);
      expect(subjectTopics(findSubject(rows, id), 5), isEmpty, reason: 'form 5 topics removed');

      // Hidden: off every menu and the subject page does not open.
      await admin.from('subjects').update({'is_active': false}).eq('id', id);
      rows = await reload();
      expect(levelSubjects(rows, 'o-level').map((s) => s.id), isNot(contains(id)));
      expect(levelSubjects(rows, 'a-level', 'arts').map((s) => s.id), isNot(contains(id)));
      expect(findSubject(rows, id), isNull);
    } finally {
      await admin.from('subjects').delete().eq('id', id);
      await asStudent.auth.signOut();
    }
  }, skip: skip, timeout: const Timeout(Duration(minutes: 2)));
}
