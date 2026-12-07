/// The subjects students can open, by level, and each subject's topics.
///
/// Since the web repo's migration 20261209120000_subjects_in_database the
/// `subjects` table is the catalogue: forms, the A-Level list (groups), topics
/// per form, shown or hidden (is_active) and menu order. What an admin adds,
/// renames, hides or deletes reaches students. The fixed lists here are used
/// only when the table has no such columns (an older database, or offline
/// with nothing loaded).
///
/// Same rules as the web app's src/lib/subjects.js (levelSubjects,
/// findSubject, subjectTopics).
library;

import 'models/subject_model.dart';
import 'models/syllabus_topic_model.dart';

/// Route ids "1"–"13" are the app's own; database subject ids of the subjects
/// the apps knew before map to the same key, so notes, videos and memorize
/// items stored against either one match. Keys are the subjects' slugs.
const Map<String, String> subjectMap = {
  '1': 'mathematics',
  '8b5e28a5-d8cf-4351-a982-1df3e0cf5581': 'mathematics',
  '2': 'physics',
  'c4a631bf-9d0a-42c2-8411-9f9361ad22f0': 'physics',
  '3': 'chemistry',
  'a5e01df3-8f0a-493e-bc5d-6c1f2ea8b21c': 'chemistry',
  '4': 'biology',
  '58d0421e-1f7c-473d-bd83-aa1e8f25b290': 'biology',
  '5': 'kiswahili',
  'fb4e29c8-d1ff-4841-b0db-e3a2410a8d67': 'kiswahili',
  '6': 'english',
  '24e0b04a-4712-4c6e-821f-e8b84fb68d99': 'english',
  '7': 'history',
  'ad06c3c5-9276-47b2-a4e9-913a1a6bf961': 'history',
  '8': 'geography',
  'ef4ef667-27ea-47c1-8414-0e6ef37d16ba': 'geography',
  '9': 'civics',
  '068e1a17-b769-42b7-84fe-19a9d28c31cb': 'civics',
  '10': 'economics',
  '11': 'commerce',
  '12': 'basic_applied_mathematics',
  '13': 'general_studies',
};

/// The app's own subject list, used only before the database has a catalogue.
const List<SubjectModel> initialSubjects = [
  SubjectModel(id: '1', nameSw: 'Hisabati', nameEn: 'Mathematics', formLevels: [1, 2, 3, 4, 5, 6], iconKey: 'Calculator'),
  SubjectModel(id: '2', nameSw: 'Fizikia', nameEn: 'Physics', formLevels: [1, 2, 3, 4, 5, 6], iconKey: 'Atom'),
  SubjectModel(id: '3', nameSw: 'Kemia', nameEn: 'Chemistry', formLevels: [1, 2, 3, 4, 5, 6], iconKey: 'Flask'),
  SubjectModel(id: '4', nameSw: 'Biolojia', nameEn: 'Biology', formLevels: [1, 2, 3, 4, 5, 6], iconKey: 'Dna'),
  SubjectModel(id: '5', nameSw: 'Kiswahili', nameEn: 'Kiswahili', formLevels: [1, 2, 3, 4, 5, 6], iconKey: 'BookOpen'),
  SubjectModel(id: '6', nameSw: 'Kiingereza', nameEn: 'English Language', formLevels: [1, 2, 3, 4, 5, 6], iconKey: 'Languages'),
  SubjectModel(id: '7', nameSw: 'Historia', nameEn: 'History', formLevels: [1, 2, 3, 4, 5, 6], iconKey: 'History'),
  SubjectModel(id: '8', nameSw: 'Jiografia', nameEn: 'Geography', formLevels: [1, 2, 3, 4, 5, 6], iconKey: 'Globe'),
  SubjectModel(id: '9', nameSw: 'Uraia', nameEn: 'Civics', formLevels: [1, 2, 3, 4], iconKey: 'Users'),
  SubjectModel(id: '10', nameSw: 'Uchumi', nameEn: 'Economics', formLevels: [5, 6], iconKey: 'TrendingUp'),
  SubjectModel(id: '11', nameSw: 'Biashara', nameEn: 'Commerce', formLevels: [5, 6], iconKey: 'ShoppingBag'),
  SubjectModel(id: '12', nameSw: 'Hisabati ya Tahasusi', nameEn: 'Basic Applied Mathematics', formLevels: [5, 6], iconKey: 'FileSpreadsheet'),
  SubjectModel(id: '13', nameSw: 'Stadi za Kazi/Maarifa', nameEn: 'General Studies', formLevels: [5, 6], iconKey: 'Compass'),
];

/// The fixed menus, in the web's order (used only without a catalogue).
const oLevelSubjectIds = ['1', '2', '3', '4', '6', '5', '7', '8', '9'];
const aLevelScienceIds = ['1', '2', '3', '4', '12', '13'];
const aLevelArtsIds = ['7', '10', '11', '6', '5', '8'];

/// The key ("mathematics", ...) of a route or database id, or null.
String? subjectKey(String? id) => id == null ? null : subjectMap[id];

/// The key of a subject: its slug, else its id's key. Null for admin-added.
String? subjectKeyOf(SubjectModel s) => s.slug ?? subjectMap[s.id];

/// Does content stored against [subjectId] (a database id, or one of the
/// app's numbers "1"–"13") belong to [subject]?
bool belongsToSubject(String? subjectId, SubjectModel subject) {
  if (subjectId == null || subjectId.isEmpty) return false;
  if (subjectId == subject.id) return true;
  final key = subjectKeyOf(subject);
  return key != null && subjectMap[subjectId] == key;
}

/// Do the rows hold the database catalogue (topics and is_active columns)?
bool hasSubjectCatalog(List<SubjectModel> rows) => rows.any((r) => r.fromCatalog);

int _byMenuOrder(SubjectModel a, SubjectModel b) {
  final o = a.sortOrder.compareTo(b.sortOrder);
  return o != 0 ? o : a.nameEn.toLowerCase().compareTo(b.nameEn.toLowerCase());
}

/// The subjects of a level: 'o-level' (any of Forms 1-4), or 'a-level' with
/// [group] 'science' or 'arts' (Forms 5-6; a subject with no group is in
/// both). Hidden subjects are left out.
List<SubjectModel> levelSubjects(List<SubjectModel> rows, String level, [String? group]) {
  if (!hasSubjectCatalog(rows)) {
    final ids = level != 'a-level' ? oLevelSubjectIds : (group == 'arts' ? aLevelArtsIds : aLevelScienceIds);
    return [for (final id in ids) initialSubjects.firstWhere((s) => s.id == id)];
  }
  return rows.where((s) {
    if (!s.isActive) return false;
    if (level != 'a-level') return s.formLevels.any((f) => f >= 1 && f <= 4);
    return s.formLevels.any((f) => f >= 5) && (s.groups.isEmpty || s.groups.contains(group));
  }).toList()
    ..sort(_byMenuOrder);
}

/// The subject a route id names: a database id, or an older link's number
/// ("/subjects/4") matched by the subject's slug. A hidden subject, or one
/// the catalogue no longer has, is not found (null).
SubjectModel? findSubject(List<SubjectModel> rows, String id) {
  final key = subjectKey(id);
  SubjectModel? row;
  for (final s in rows) {
    if (s.id == id) {
      row = s;
      break;
    }
  }
  if (row == null && key != null) {
    for (final s in rows) {
      if (s.slug == key || subjectMap[s.id] == key) {
        row = s;
        break;
      }
    }
  }
  if (row != null) return row.isActive ? row : null;
  if (hasSubjectCatalog(rows)) return null;
  for (final s in initialSubjects) {
    if (s.id == id || (key != null && subjectMap[s.id] == key)) return s;
  }
  return null;
}

/// The topics of [subject] for [form], in the admin's order (one name, shown
/// as written in either language). Only a row with no `topics` field falls
/// back to the app's fixed syllabus list.
List<SyllabusTopic> subjectTopics(SubjectModel? subject, int form) {
  if (subject == null) return const [];
  final topics = subject.topics;
  if (topics != null) {
    return [for (final name in topics['$form'] ?? const <String>[]) SyllabusTopic(en: name, sw: name)];
  }
  final key = subjectKeyOf(subject) ?? subject.nameEn.toLowerCase();
  return syllabusTopicsData[key]?[form] ?? const [];
}
