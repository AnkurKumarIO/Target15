class ScheduleSlotItem {
  const ScheduleSlotItem({
    required this.time,
    required this.activity,
  });

  final String time;
  final String activity;
}

class ParsedPostBody {
  const ParsedPostBody({
    this.category,
    this.dateLabel,
    this.timeLabel,
    this.venueLabel,
    this.slots = const [],
    required this.bodyText,
  });

  final String? category;
  final String? dateLabel;
  final String? timeLabel;
  final String? venueLabel;
  final List<ScheduleSlotItem> slots;
  final String bodyText;

  bool get hasScheduleMetadata =>
      category != null ||
      dateLabel != null ||
      timeLabel != null ||
      venueLabel != null ||
      slots.isNotEmpty;
}

abstract final class PostScheduleFormatter {
  static const List<String> categories = [
    'Announcement',
    'Schedule',
    'Exam / Deadline',
    'Lab Update',
  ];

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String formatDate(DateTime date) {
    final wd = _weekdays[date.weekday - 1];
    final mo = _months[date.month - 1];
    return '$wd, ${date.day} $mo ${date.year}';
  }

  /// Combines optional schedule metadata with [bodyText] so it persists cleanly
  /// in the existing `group_posts.body` column without requiring DB changes.
  static String composeBody({
    required String bodyText,
    String? category,
    String? dateLabel,
    String? timeLabel,
    String? venueLabel,
    List<ScheduleSlotItem> slots = const [],
  }) {
    final metaLines = <String>[];

    final cleanCat = category?.trim();
    if (cleanCat != null &&
        cleanCat.isNotEmpty &&
        cleanCat != 'Announcement') {
      metaLines.add('[$cleanCat]');
    }
    if (dateLabel != null && dateLabel.trim().isNotEmpty) {
      metaLines.add('Date: ${dateLabel.trim()}');
    }
    if (timeLabel != null && timeLabel.trim().isNotEmpty) {
      metaLines.add('Time: ${timeLabel.trim()}');
    }
    if (venueLabel != null && venueLabel.trim().isNotEmpty) {
      metaLines.add('Venue: ${venueLabel.trim()}');
    }
    final validSlots = slots
        .where((s) => s.time.trim().isNotEmpty && s.activity.trim().isNotEmpty)
        .toList();
    if (validSlots.isNotEmpty) {
      metaLines.add('Schedule:');
      for (final slot in validSlots) {
        metaLines.add('• ${slot.time.trim()} — ${slot.activity.trim()}');
      }
    }

    final cleanBody = bodyText.trim();
    if (metaLines.isEmpty) return cleanBody;
    if (cleanBody.isEmpty) return metaLines.join('\n');
    return '${metaLines.join('\n')}\n\n$cleanBody';
  }

  /// Extracts structured schedule metadata from the top of [rawBody] if present.
  static ParsedPostBody parseBody(String rawBody) {
    if (rawBody.trim().isEmpty) {
      return const ParsedPostBody(bodyText: '');
    }

    final lines = rawBody.split('\n');
    var idx = 0;

    String? category;
    String? dateLabel;
    String? timeLabel;
    String? venueLabel;
    final slots = <ScheduleSlotItem>[];
    var inScheduleBlock = false;

    while (idx < lines.length) {
      final line = lines[idx].trim();
      if (line.isEmpty) {
        // Blank line terminates the structured header once anything was matched.
        if (category != null ||
            dateLabel != null ||
            timeLabel != null ||
            venueLabel != null ||
            slots.isNotEmpty) {
          idx++;
          break;
        }
        idx++;
        continue;
      }

      if (idx == 0 && line.startsWith('[') && line.endsWith(']') && line.length > 2) {
        category = line.substring(1, line.length - 1).trim();
        inScheduleBlock = false;
        idx++;
        continue;
      }
      if (line.startsWith('Date:')) {
        dateLabel = line.substring('Date:'.length).trim();
        inScheduleBlock = false;
        idx++;
        continue;
      }
      if (line.startsWith('Time:')) {
        timeLabel = line.substring('Time:'.length).trim();
        inScheduleBlock = false;
        idx++;
        continue;
      }
      if (line.startsWith('Venue:')) {
        venueLabel = line.substring('Venue:'.length).trim();
        inScheduleBlock = false;
        idx++;
        continue;
      }
      if (line == 'Schedule:') {
        inScheduleBlock = true;
        idx++;
        continue;
      }
      if (inScheduleBlock && (line.startsWith('•') || line.startsWith('-'))) {
        final content = line.substring(1).trim();
        final sepIdx = content.contains('—')
            ? content.indexOf('—')
            : content.indexOf(' - ');
        if (sepIdx > 0) {
          final time = content.substring(0, sepIdx).trim();
          final activity = content
              .substring(sepIdx + (content.contains('—') ? 1 : 3))
              .trim();
          slots.add(ScheduleSlotItem(time: time, activity: activity));
        } else {
          slots.add(ScheduleSlotItem(time: '', activity: content));
        }
        idx++;
        continue;
      }
      break;
    }

    final remaining = lines.sublist(idx).join('\n').trim();
    return ParsedPostBody(
      category: category,
      dateLabel: dateLabel,
      timeLabel: timeLabel,
      venueLabel: venueLabel,
      slots: slots,
      bodyText: remaining,
    );
  }
}
