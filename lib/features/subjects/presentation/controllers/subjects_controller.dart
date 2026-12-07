import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../account/presentation/controllers/account_controller.dart';
import '../../domain/models/subject_model.dart';
import '../../domain/models/syllabus_topic_model.dart';
import '../../domain/subject_catalog.dart';

export '../../domain/subject_catalog.dart';

/// The form the student picked (level screen or subject page), if any.
final pickedFormLevelProvider = StateProvider<int?>((ref) => null);

/// Form (1 to 6) whose content is shown: the student's pick, otherwise their
/// own form. (It used to be one value recomputed from the profile, so a
/// profile reload threw the pick away mid-way through a subject.)
final selectedFormLevelProvider = Provider<int>((ref) {
  final picked = ref.watch(pickedFormLevelProvider);
  if (picked != null) return picked;
  return ref.watch(userProfileProvider).value?.formLevel ?? 4;
});

/// Subject search query.
final subjectSearchQueryProvider = StateProvider<String>((ref) => '');

/// The subject catalogue from Supabase (every row, hidden ones included; the
/// menus filter with [levelSubjects]). Home and app resume invalidate it, so
/// admin changes reach students without a restart. Offline, or on a failed
/// query, the app's own list.
final subjectsListProvider = FutureProvider<List<SubjectModel>>((ref) async {
  try {
    final client = ref.watch(supabaseClientProvider);
    final response = await client.from('subjects').select();
    if (response.isNotEmpty) {
      return response.map((row) => SubjectModel.fromMap(row)).toList();
    }
  } catch (_) {
    // Fallback to initial subjects if offline or query fails
  }
  return initialSubjects;
});

/// A subject a student cannot open: hidden by an admin, or no longer listed.
class SubjectNotFound implements Exception {
  const SubjectNotFound();
}

/// Data container for Subject Detail View.
class SubjectDetailData {
  final SubjectModel subject;
  final List<SubjectNoteItem> notes;
  final List<SubjectMaterialItem> materials;
  final List<SubjectMemorizeItem> memorizeItems;
  final List<SyllabusTopic> topics;
  final bool hasAccess;

  const SubjectDetailData({
    required this.subject,
    required this.notes,
    required this.materials,
    required this.memorizeItems,
    required this.topics,
    required this.hasAccess,
  });
}

/// Provider for fetching Subject Detail data for a specific subject ID.
final subjectDetailProvider =
    FutureProvider.family<SubjectDetailData, String>((ref, subjectId) async {
  final client = ref.watch(supabaseClientProvider);
  final subjects = await ref.watch(subjectsListProvider.future);
  final formLevel = ref.watch(selectedFormLevelProvider);
  final userProfile = ref.watch(userProfileProvider).value;

  // 1. Locate Subject (hidden or removed subjects do not open)
  final subject = findSubject(subjects, subjectId);
  if (subject == null) throw const SubjectNotFound();

  // 2. Fetch Notes from Supabase
  List<SubjectNoteItem> notes = [];
  try {
    final notesRes = await client
        .from('notes')
        .select('*, profiles(full_name), text_content, file_type')
        .eq('status', 'approved');

    notes = notesRes
        .map((n) => SubjectNoteItem.fromMap(n))
        .where((n) =>
            belongsToSubject(n.subjectId, subject) &&
            n.formLevel == formLevel)
        .toList();
  } catch (_) {}

  // 3. Fetch Learning Materials
  List<SubjectMaterialItem> materials = [];
  try {
    final matRes = await client
        .from('learning_materials')
        .select()
        .eq('status', 'published');

    materials = matRes
        .map((m) => SubjectMaterialItem.fromMap(m))
        .where((m) =>
            belongsToSubject(m.subjectId, subject) &&
            m.formLevel == formLevel)
        .toList();
  } catch (_) {}

  // 4. Fetch Memorize Items
  List<SubjectMemorizeItem> memorizeItems = [];
  try {
    final memRes = await client
        .from('memorize_items')
        .select()
        .eq('is_published', true);

    memorizeItems = memRes
        .map((m) => SubjectMemorizeItem.fromMap(m))
        .where((m) =>
            belongsToSubject(m.subjectId, subject) &&
            m.formLevel == formLevel)
        .toList();
  } catch (_) {}

  // 5. Syllabus Topics
  final topics = subjectTopics(subject, formLevel);

  // 6. Access entitlement verification (Server-aligned check)
  final hasAccess = userProfile != null && userProfile.hasAccess;

  return SubjectDetailData(
    subject: subject,
    notes: notes,
    materials: materials,
    memorizeItems: memorizeItems,
    topics: topics,
    hasAccess: hasAccess,
  );
});
