/// Which syllabus topic a note, file or card shows under on a subject page.
/// The topic the admin chose decides, and nothing else: no guessing from the
/// title or description. An item shows under ONE topic at most; an item whose
/// topic is empty or not in this form's syllabus shows under "More resources".
/// Case, spaces, apostrophes and punctuation are ignored, and the topic may be
/// stored in English or Kiswahili.
/// The website uses the same rule (src/lib/topicPlacement.js);
/// shared cases: test/fixtures/topic_placement_cases.json.
library;

final _apostrophes = RegExp('[‘’ʼ`\']');
final _gaps = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

String normTopic(String? s) => (s ?? '')
    .toLowerCase()
    .replaceAll(_apostrophes, '')
    .replaceAll(_gaps, ' ')
    .trim();

/// The index in [topics] of the topic named by [topic], or -1. Each entry of
/// [topics] holds that topic's names (English, Kiswahili).
int topicIndexFor(String? topic, List<List<String>> topics) {
  final own = normTopic(topic);
  if (own.isEmpty) return -1;
  return topics.indexWhere((names) => names.any((n) => normTopic(n) == own));
}
