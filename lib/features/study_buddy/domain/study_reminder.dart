import 'dart:convert';

class StudyReminder {
  const StudyReminder({
    required this.id,
    required this.title,
    required this.subject,
    required this.remindAt,
  });

  final int id;
  final String title;
  final String subject;
  final DateTime remindAt;

  Map<String, Object> toJson() => {
        'id': id,
        'title': title,
        'subject': subject,
        'remindAt': remindAt.toIso8601String(),
      };

  factory StudyReminder.fromJson(Map<String, dynamic> json) {
    return StudyReminder(
      id: json['id'] as int,
      title: json['title'] as String,
      subject: json['subject'] as String,
      remindAt: DateTime.parse(json['remindAt'] as String),
    );
  }

  static List<StudyReminder> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('Study reminders must be a list.');
    }
    return decoded.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid study reminder entry.');
      }
      return StudyReminder.fromJson(item);
    }).toList()
      ..sort((a, b) => a.remindAt.compareTo(b.remindAt));
  }

  static String encodeList(List<StudyReminder> reminders) =>
      jsonEncode(reminders.map((reminder) => reminder.toJson()).toList());
}
