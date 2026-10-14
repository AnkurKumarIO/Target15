import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:flutter/material.dart';

class MainPagePlaceholder extends StatefulWidget {
  const MainPagePlaceholder({super.key});

  @override
  State<MainPagePlaceholder> createState() => _MainPagePlaceholderState();
}

class _MainPagePlaceholderState extends State<MainPagePlaceholder> {
  final List<String> _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  int _selectedDayIndex = 0;

  final List<_ScheduleItem> _schedule = const [
    _ScheduleItem(
      title: 'Data Structures & Algorithms',
      subtitle: 'Prof. R. Sharma',
      time: '08:00 - 09:00',
      tag: 'Lecture',
      room: 'Room 204',
      color: Color(0xFF5B8FD4),
    ),
    _ScheduleItem(
      title: 'Operating Systems',
      subtitle: 'Prof. A. Verma',
      time: '09:30 - 10:30',
      tag: 'Lecture',
      room: 'Room 301',
      color: Color(0xFF8B6FD4),
    ),
    _ScheduleItem(
      title: 'Coding Club Sprint',
      subtitle: 'Hackathon prep session',
      time: '14:00 - 15:30',
      tag: 'Club',
      room: 'Lab 201',
      color: Color(0xFF5EBE8C),
    ),
  ];

  final List<_AttendanceItem> _attendance = const [
    _AttendanceItem(
      subject: 'DSA',
      title: 'Data Structures',
      attended: 25,
      total: 28,
      color: Color(0xFF5B8FD4),
    ),
    _AttendanceItem(
      subject: 'OS',
      title: 'Operating Systems',
      attended: 15,
      total: 24,
      color: Color(0xFF8B6FD4),
    ),
    _AttendanceItem(
      subject: 'DBMS',
      title: 'Database Systems',
      attended: 17,
      total: 22,
      color: Color(0xFF5EBE8C),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final background = brightness == Brightness.dark
        ? AppColors.backgroundDark
        : AppColors.backgroundLight;
    final surface = brightness == Brightness.dark
        ? AppColors.surfaceDark
        : AppColors.surfaceLight;
    final muted = brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final text = brightness == Brightness.dark
        ? AppColors.textPrimaryDark
        : AppColors.textPrimaryLight;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, text, muted),
              const SizedBox(height: 18),
              _buildDaySelector(surface, text, muted),
              const SizedBox(height: 20),
              _buildSectionTitle('Today’s agenda', text),
              const SizedBox(height: 12),
              ..._schedule.map((item) => _ScheduleTile(item: item)),
              const SizedBox(height: 20),
              _buildSectionTitle('Attendance', text),
              const SizedBox(height: 12),
              ..._attendance.map((item) => _AttendanceTile(item: item)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Color text, Color muted) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Good evening,',
                style: AppTextStyles.bodyMedium.copyWith(color: muted),
              ),
              const SizedBox(height: 4),
              Text(
                'Arjun Mehta',
                style: AppTextStyles.displayMedium.copyWith(color: text),
              ),
            ],
          ),
        ),
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.primaryLight.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.3)),
          ),
          child: const Icon(Icons.notifications_outlined, color: AppColors.primaryLight),
        ),
      ],
    );
  }

  Widget _buildDaySelector(Color surface, Color text, Color muted) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderDark.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: List.generate(_days.length, (index) {
          final selected = index == _selectedDayIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedDayIndex = index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? AppColors.primaryLight.withValues(alpha: 0.18) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    _days[index],
                    style: AppTextStyles.labelMedium.copyWith(
                      color: selected ? AppColors.primaryLight : muted,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildSectionTitle(String title, Color text) {
    return Text(
      title,
      style: AppTextStyles.titleLarge.copyWith(color: text),
    );
  }
}

class _ScheduleTile extends StatelessWidget {
  final _ScheduleItem item;

  const _ScheduleTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final surface = brightness == Brightness.dark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final text = brightness == Brightness.dark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final muted = brightness == Brightness.dark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderDark.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.only(top: 6, right: 12),
            decoration: BoxDecoration(
              color: item.color,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: AppTextStyles.titleMedium.copyWith(color: text),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: item.color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item.tag,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: item.color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  item.subtitle,
                  style: AppTextStyles.bodyMedium.copyWith(color: muted),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.access_time_outlined, size: 14, color: AppColors.primaryLight),
                    const SizedBox(width: 6),
                    Text(item.time, style: AppTextStyles.bodySmall.copyWith(color: muted)),
                    const SizedBox(width: 16),
                    const Icon(Icons.location_on_outlined, size: 14, color: AppColors.primaryLight),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(item.room, style: AppTextStyles.bodySmall.copyWith(color: muted)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceTile extends StatelessWidget {
  final _AttendanceItem item;

  const _AttendanceTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final surface = brightness == Brightness.dark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final text = brightness == Brightness.dark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final muted = brightness == Brightness.dark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    final ratio = item.total == 0 ? 0.0 : item.attended / item.total;
    final statusColor = ratio >= 0.75
        ? AppColors.success
        : ratio >= 0.65
            ? AppColors.warning
            : AppColors.error;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderDark.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    item.subject,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: item.color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: AppTextStyles.titleMedium.copyWith(color: text),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.attended}/${item.total} classes attended',
                      style: AppTextStyles.bodySmall.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${(ratio * 100).round()}%',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.borderDark.withValues(alpha: 0.35),
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleItem {
  final String title;
  final String subtitle;
  final String time;
  final String tag;
  final String room;
  final Color color;

  const _ScheduleItem({
    required this.title,
    required this.subtitle,
    required this.time,
    required this.tag,
    required this.room,
    required this.color,
  });
}

class _AttendanceItem {
  final String subject;
  final String title;
  final int attended;
  final int total;
  final Color color;

  const _AttendanceItem({
    required this.subject,
    required this.title,
    required this.attended,
    required this.total,
    required this.color,
  });
}
