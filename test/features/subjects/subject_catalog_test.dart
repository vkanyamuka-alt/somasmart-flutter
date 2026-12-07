import 'package:flutter_test/flutter_test.dart';
import 'package:somasmart_flutter/features/subjects/domain/models/subject_model.dart';
import 'package:somasmart_flutter/features/subjects/domain/models/syllabus_topic_model.dart';
import 'package:somasmart_flutter/features/subjects/domain/subject_catalog.dart';

/// Rows as the `subjects` table returns them since the web repo's migration
/// 20261209120000_subjects_in_database (same rules as src/lib/subjects.js).
Map<String, dynamic> row(String id, String name,
        {String? slug, List<int> forms = const [1, 2, 3, 4, 5, 6], List<String> groups = const [],
        Map<String, dynamic> topics = const {}, bool active = true, int order = 1000}) =>
    {
      'id': id,
      'name_en': name,
      'name_sw': name,
      'slug': slug,
      'form_levels': forms,
      'groups': groups,
      'topics': topics,
      'is_active': active,
      'sort_order': order,
    };

const mathsId = '8b5e28a5-d8cf-4351-a982-1df3e0cf5581';
const kiswId = 'fb4e29c8-d1ff-4841-b0db-e3a2410a8d67';

List<SubjectModel> catalog() => [
      row(mathsId, 'Mathematics', slug: 'mathematics', groups: ['science'], order: 10, topics: {
        '1': ['Numbers', 'Fractions'],
        '5': ['Calculus'],
      }),
      row(kiswId, 'Kiswahili', slug: 'kiswahili', groups: ['arts'], order: 60),
      // Admin-added: no slug, O-Level only, before Kiswahili in the menu.
      row('aaaaaaaa-0000-4000-8000-000000000001', 'Historia ya Tanzania na maadili',
          forms: [1, 2], order: 55, topics: {'1': ['Uhuru']}),
      // Hidden by the admin.
      row('a5e01df3-8f0a-493e-bc5d-6c1f2ea8b21c', 'Chemistry', slug: 'chemistry', groups: ['science'], order: 30, active: false),
      // A-Level, no group: in both streams.
      row('aaaaaaaa-0000-4000-8000-000000000002', 'General Paper', forms: [5, 6], order: 200),
      row('b1f0c0de-0000-4000-8000-00000000000a', 'Economics', slug: 'economics', forms: [5, 6], groups: ['arts'], order: 100),
    ].map(SubjectModel.fromMap).toList();

void main() {
  test('O-Level lists active subjects with any of Forms 1-4, in menu order', () {
    expect(levelSubjects(catalog(), 'o-level').map((s) => s.nameEn), [
      'Mathematics',
      'Historia ya Tanzania na maadili',
      'Kiswahili',
    ]);
  });

  test('A-Level streams hold Form 5-6 subjects of that group, or with no group', () {
    expect(levelSubjects(catalog(), 'a-level', 'science').map((s) => s.nameEn), ['Mathematics', 'General Paper']);
    expect(levelSubjects(catalog(), 'a-level', 'arts').map((s) => s.nameEn), ['Kiswahili', 'Economics', 'General Paper']);
  });

  test('a renamed subject shows the new name; equal order sorts by name', () {
    final rows = [
      row('x2', 'Zoology', order: 5),
      row('x1', 'Agriculture', order: 5),
      row(mathsId, 'Hisabati Mpya', slug: 'mathematics', order: 1),
    ].map(SubjectModel.fromMap).toList();
    expect(levelSubjects(rows, 'o-level').map((s) => s.nameEn), ['Hisabati Mpya', 'Agriculture', 'Zoology']);
  });

  test('findSubject: database id, an older numeric link by slug, hidden is not found', () {
    final rows = catalog();
    expect(findSubject(rows, mathsId)?.nameEn, 'Mathematics');
    expect(findSubject(rows, '1')?.id, mathsId, reason: 'old /subjects/1 link');
    expect(findSubject(rows, '10')?.nameEn, 'Economics', reason: 'matched by slug');
    expect(findSubject(rows, '3'), isNull, reason: 'Chemistry is hidden');
    expect(findSubject(rows, '4'), isNull, reason: 'Biology is not in the catalogue');
    expect(findSubject(rows, 'aaaaaaaa-0000-4000-8000-000000000001')?.nameEn, 'Historia ya Tanzania na maadili');
  });

  test('topics come from topics[form] as written, in either language', () {
    final maths = findSubject(catalog(), mathsId);
    expect(subjectTopics(maths, 1).map((t) => [t.en, t.sw]), [
      ['Numbers', 'Numbers'],
      ['Fractions', 'Fractions'],
    ]);
    expect(subjectTopics(maths, 5).single.en, 'Calculus');
    expect(subjectTopics(maths, 2), isEmpty, reason: 'a form with no topics has none (no fixed fallback)');
    expect(subjectTopics(findSubject(catalog(), 'aaaaaaaa-0000-4000-8000-000000000001'), 1).single.en, 'Uhuru');
  });

  test('only a row with no topics field falls back to the fixed syllabus', () {
    final old = SubjectModel.fromMap({'id': mathsId, 'name_en': 'Mathematics', 'name_sw': 'Hisabati', 'form_levels': [1]});
    expect(old.topics, isNull);
    expect(old.fromCatalog, isFalse);
    expect(subjectTopics(old, 1).map((t) => t.en), syllabusTopicsData['mathematics']![1]!.map((t) => t.en));
  });

  test('without a catalogue the fixed menus are used', () {
    expect(levelSubjects(initialSubjects, 'o-level').map((s) => s.id), oLevelSubjectIds);
    expect(levelSubjects(initialSubjects, 'a-level', 'arts').map((s) => s.id), aLevelArtsIds);
    expect(findSubject(initialSubjects, '4')?.nameEn, 'Biology');
    expect(findSubject(initialSubjects, mathsId)?.id, '1');
  });

  test('content belongs to a subject by id, or by the slug of an older id', () {
    final rows = catalog();
    final maths = findSubject(rows, mathsId)!;
    final economics = findSubject(rows, '10')!;
    final added = findSubject(rows, 'aaaaaaaa-0000-4000-8000-000000000001')!;
    expect(belongsToSubject(mathsId, maths), isTrue);
    expect(belongsToSubject('1', maths), isTrue);
    expect(belongsToSubject('10', economics), isTrue);
    expect(belongsToSubject(kiswId, maths), isFalse);
    expect(belongsToSubject('aaaaaaaa-0000-4000-8000-000000000001', added), isTrue);
    expect(belongsToSubject('some-other-uuid', added), isFalse, reason: 'two unknown ids are not the same subject');
    expect(belongsToSubject('12', added), isFalse);
  });

  test('one name: a row with only one name filled uses it for both', () {
    final s = SubjectModel.fromMap({'id': 'x', 'name_en': 'Agriculture', 'name_sw': '', 'topics': {}, 'is_active': true});
    expect(s.nameSw, 'Agriculture');
    expect(s.fromCatalog, isTrue);
  });
}
