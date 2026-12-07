/// Subject data model matching Supabase `subjects` table.
///
/// Since the web repo's migration 20261209120000_subjects_in_database the
/// table is the catalogue: [slug], [groups], [topics], [isActive] and
/// [sortOrder] come from the admin's subject editor.
class SubjectModel {
  final String id;
  final String nameSw;
  final String nameEn;
  final List<int> formLevels;
  final String iconKey;
  final String? description;

  /// Stable short name of the subjects the apps knew before (`mathematics`,
  /// `kiswahili`, ...); null for subjects an admin added.
  final String? slug;

  /// A-Level lists the subject shows in (`science`, `arts`); empty = both.
  final List<String> groups;

  /// Topics per form, `{"1": ["Numbers", ...]}`; null when the row has no
  /// `topics` field (an older database, or the app's fixed list).
  final Map<String, List<String>>? topics;

  /// False hides the subject from students.
  final bool isActive;

  /// Menu order (then name).
  final int sortOrder;

  /// The row came from a database that has the catalogue columns.
  final bool fromCatalog;

  const SubjectModel({
    required this.id,
    required this.nameSw,
    required this.nameEn,
    required this.formLevels,
    required this.iconKey,
    this.description,
    this.slug,
    this.groups = const [],
    this.topics,
    this.isActive = true,
    this.sortOrder = 1000,
    this.fromCatalog = false,
  });

  factory SubjectModel.fromMap(Map<String, dynamic> map) {
    List<int> levels = [1, 2, 3, 4];
    if (map['form_levels'] is List) {
      levels = (map['form_levels'] as List)
          .whereType<num>()
          .map((e) => e.toInt())
          .toList();
    }

    Map<String, List<String>>? topics;
    final rawTopics = map['topics'];
    if (rawTopics is Map) {
      topics = {
        for (final e in rawTopics.entries)
          if (e.value is List)
            e.key.toString(): [
              for (final t in e.value as List)
                if (t != null && t.toString().trim().isNotEmpty) t.toString(),
            ],
      };
    }

    final nameEn = (map['name_en'] as String?)?.trim();
    final nameSw = (map['name_sw'] as String?)?.trim();
    return SubjectModel(
      id: map['id']?.toString() ?? '',
      // One name per subject now; older rows may still hold two.
      nameEn: (nameEn?.isNotEmpty ?? false) ? nameEn! : ((nameSw?.isNotEmpty ?? false) ? nameSw! : 'Subject'),
      nameSw: (nameSw?.isNotEmpty ?? false) ? nameSw! : ((nameEn?.isNotEmpty ?? false) ? nameEn! : 'Somo'),
      formLevels: levels,
      iconKey: map['icon'] as String? ?? 'BookOpen',
      description: map['description'] as String?,
      slug: (map['slug'] as String?)?.trim().isNotEmpty == true ? (map['slug'] as String).trim() : null,
      groups: map['groups'] is List ? [for (final g in map['groups'] as List) g.toString()] : const [],
      topics: topics,
      isActive: map['is_active'] != false,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 1000,
      fromCatalog: rawTopics is Map && map.containsKey('is_active'),
    );
  }
}
