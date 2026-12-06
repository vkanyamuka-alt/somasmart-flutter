import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:somasmart_flutter/core/utils/topic_placement.dart';
import 'package:somasmart_flutter/features/subjects/domain/models/syllabus_topic_model.dart';

/// The website runs the same cases (src/lib/topicPlacementCases.json), so a
/// note shows under the same single topic in both apps.
void main() {
  final cases = (jsonDecode(
    File('test/fixtures/topic_placement_cases.json').readAsStringSync(),
  ) as List).cast<Map<String, dynamic>>();
  final physics1 = syllabusTopicsData['physics']![1]!;
  final names = [
    for (final t in physics1) [t.en, t.sw],
  ];

  group('topicIndexFor: shared cases', () {
    for (final c in cases) {
      test(c['name'], () {
        final i = topicIndexFor(c['topic'] as String?, names);
        expect(i >= 0 ? physics1[i].en : null, c['expect']);
      });
    }
  });

  test(
    'no two topics of a form share a name, so an item never shows twice',
    () {
      for (final forms in syllabusTopicsData.values) {
        for (final list in forms.values) {
          for (final t in list) {
            final same = list.where(
              (u) =>
                  topicIndexFor(t.en, [
                        [u.en, u.sw],
                      ]) ==
                      0 ||
                  topicIndexFor(t.sw, [
                        [u.en, u.sw],
                      ]) ==
                      0,
            );
            expect(same.length, 1, reason: t.en);
          }
        }
      }
    },
  );
}
