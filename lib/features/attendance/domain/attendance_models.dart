import 'dart:convert';

const int maxAttendanceSubjects = 10;

enum AttendanceMark {
  present,
  absent;

  String toJsonValue() => name;

  static AttendanceMark? fromJsonValue(String? raw) {
    switch (raw) {
      case 'present':
        return AttendanceMark.present;
      case 'absent':
        return AttendanceMark.absent;
      default:
        return null;
    }
  }
}

/// Normalizes [date] into a `yyyy-MM-dd` local-calendar key.
String formatAttendanceDateKey(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Parses a `yyyy-MM-dd` key back into a local [DateTime], or `null` if invalid.
DateTime? parseAttendanceDateKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

class AttendanceSubject {
  const AttendanceSubject({
    required this.id,
    required this.name,
    this.marks = const <String, AttendanceMark>{},
  });

  final String id;
  final String name;

  /// Map of `yyyy-MM-dd` -> [AttendanceMark] (`present` or `absent`).
  /// Unscheduled / unmarked days are omitted.
  final Map<String, AttendanceMark> marks;

  int get presentCount =>
      marks.values.where((m) => m == AttendanceMark.present).length;

  int get absentCount =>
      marks.values.where((m) => m == AttendanceMark.absent).length;

  int get totalMarked => marks.length;

  double get percentage =>
      totalMarked == 0 ? 0.0 : (presentCount / totalMarked) * 100.0;

  /// True once at least 1 class is marked and attendance falls below 75%.
  bool get isLowAttendance => totalMarked > 0 && percentage < 75.0;

  AttendanceMark? markForDate(DateTime date) =>
      marks[formatAttendanceDateKey(date)];

  AttendanceSubject copyWith({
    String? name,
    Map<String, AttendanceMark>? marks,
  }) {
    return AttendanceSubject(
      id: id,
      name: name ?? this.name,
      marks: marks ?? this.marks,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'marks': {
          for (final entry in marks.entries)
            entry.key: entry.value.toJsonValue(),
        },
      };

  factory AttendanceSubject.fromJson(Map<String, dynamic> json) {
    final rawMarks = json['marks'] as Map<String, dynamic>? ?? const {};
    final parsedMarks = <String, AttendanceMark>{};
    for (final entry in rawMarks.entries) {
      final mark = AttendanceMark.fromJsonValue(entry.value as String?);
      if (mark != null) {
        parsedMarks[entry.key] = mark;
      }
    }
    return AttendanceSubject(
      id: json['id'] as String,
      name: json['name'] as String,
      marks: parsedMarks,
    );
  }

  static String encodeList(List<AttendanceSubject> subjects) =>
      jsonEncode(subjects.map((s) => s.toJson()).toList());

  static List<AttendanceSubject> decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(AttendanceSubject.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
