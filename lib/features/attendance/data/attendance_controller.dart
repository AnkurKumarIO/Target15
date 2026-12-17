import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/storage/shared_preferences_provider.dart';
import '../domain/attendance_models.dart';

/// Injected from `main.dart` with the initialized [SharedPreferences] instance.
/// Falls back cleanly to `SharedPreferences.getInstance()` when `null`.
export 'package:college_buddy/core/storage/shared_preferences_provider.dart'
    show sharedPreferencesProvider;

String _storageKeyForUser(String? userId) {
  final suffix = (userId == null || userId.trim().isEmpty) ? 'local' : userId;
  return 'attendance_tracker_v1_$suffix';
}

final attendanceProvider =
    StateNotifierProvider<AttendanceNotifier, List<AttendanceSubject>>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  String? userId;
  try {
    userId = ref.watch(currentUserProvider)?.id;
  } catch (_) {
    // Allows standalone widget tests without initialized Supabase.
    userId = null;
  }
  return AttendanceNotifier(
    prefs: prefs,
    storageKey: _storageKeyForUser(userId),
  );
});

class AttendanceNotifier extends StateNotifier<List<AttendanceSubject>> {
  AttendanceNotifier({
    required SharedPreferences? prefs,
    required String storageKey,
  })  : _prefs = prefs,
        _storageKey = storageKey,
        super(
          prefs == null
              ? const []
              : AttendanceSubject.decodeList(prefs.getString(storageKey)),
        ) {
    if (_prefs == null) {
      _loadAsync();
    }
  }

  SharedPreferences? _prefs;
  final String _storageKey;
  int _idSeed = 0;

  Future<void> _loadAsync() async {
    try {
      final instance = await SharedPreferences.getInstance();
      _prefs = instance;
      if (!mounted) return;
      final stored =
          AttendanceSubject.decodeList(instance.getString(_storageKey));
      if (state.isEmpty && stored.isNotEmpty) {
        state = stored;
      }
    } catch (_) {
      // Safe fallback to in-memory state when prefs channel isn't mocked.
    }
  }

  Future<void> _persist(List<AttendanceSubject> next) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      await prefs.setString(
        _storageKey,
        AttendanceSubject.encodeList(next),
      );
    } catch (_) {
      // Keep in-memory state usable even if storage is unavailable in tests.
    }
  }

  /// Adds a subject by name only (enforces non-empty, unique, and max 10 cap).
  Future<void> addSubject(String rawName) async {
    final cleaned = rawName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) {
      throw ArgumentError('Please enter a subject name.');
    }
    if (state.length >= maxAttendanceSubjects) {
      throw StateError(
        'You can track at most $maxAttendanceSubjects subjects.',
      );
    }
    final exists = state.any(
      (s) => s.name.toLowerCase() == cleaned.toLowerCase(),
    );
    if (exists) {
      throw StateError('"$cleaned" is already added.');
    }

    _idSeed++;
    final subject = AttendanceSubject(
      id: 'subj_${DateTime.now().microsecondsSinceEpoch}_$_idSeed',
      name: cleaned,
    );
    final next = [...state, subject];
    state = next;
    await _persist(next);
  }

  /// Deletes a subject and all of its local attendance marks.
  Future<void> removeSubject(String subjectId) async {
    final next = state.where((s) => s.id != subjectId).toList();
    state = next;
    await _persist(next);
  }

  /// Marks [mark] (`present` or `absent`) on [date] for [subjectId].
  /// Calling with the same [mark] already set for that date reverses/unmarks it.
  Future<void> toggleMark({
    required String subjectId,
    required DateTime date,
    required AttendanceMark mark,
  }) async {
    final key = formatAttendanceDateKey(date);
    final next = [
      for (final subject in state)
        if (subject.id != subjectId)
          subject
        else
          () {
            final updatedMarks =
                Map<String, AttendanceMark>.from(subject.marks);
            if (updatedMarks[key] == mark) {
              updatedMarks.remove(key);
            } else {
              updatedMarks[key] = mark;
            }
            return subject.copyWith(marks: updatedMarks);
          }(),
    ];
    state = next;
    await _persist(next);
  }
}
