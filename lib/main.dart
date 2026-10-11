// ============================================================
//  homepage.dart — One-Stop College Life App
//  Design: Strict Dark Mode | Minimalist | Clean Typography
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0A0A0A),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const CollegeLifeApp());
}

class CollegeLifeApp extends StatelessWidget {
  const CollegeLifeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CampusOne',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
        fontFamily: 'Roboto',
        colorScheme: const ColorScheme.dark(
          primary: AppColors.white,
          secondary: AppColors.accent,
          surface: AppColors.surface,
        ),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
      ),
      home: const HomePage(),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  DESIGN TOKENS
// ─────────────────────────────────────────────────────────────
abstract class AppColors {
  static const Color background    = Color(0xFF0A0A0A);
  static const Color surface       = Color(0xFF141414);
  static const Color card          = Color(0xFF1A1A1A);
  static const Color border        = Color(0xFF2A2A2A);
  static const Color white         = Color(0xFFFFFFFF);
  static const Color textPrimary   = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFA0A0A0);
  static const Color textTertiary  = Color(0xFF666666);
  static const Color accent        = Color(0xFFFFFFFF);
  static const Color danger        = Color(0xFFE05C5C);
  static const Color safe          = Color(0xFF5EBE8C);
  static const Color warning       = Color(0xFFD4A017);
}

// ─────────────────────────────────────────────────────────────
//  DATA MODELS
// ─────────────────────────────────────────────────────────────
enum StudentRole { student, cr, acr, dr, clubHead, councilMember }

extension StudentRoleLabel on StudentRole {
  String get label {
    switch (this) {
      case StudentRole.student:       return 'Student';
      case StudentRole.cr:            return 'CR';
      case StudentRole.acr:           return 'ACR';
      case StudentRole.dr:            return 'DR';
      case StudentRole.clubHead:      return 'Club Head';
      case StudentRole.councilMember: return 'Council Member';
    }
  }
}

class ScheduleEvent {
  String id;
  String title;
  String? subtitle;
  TimeOfDay startTime;
  TimeOfDay endTime;
  ScheduleEventType type;
  String? room;

  ScheduleEvent({
    required this.id,
    required this.title,
    this.subtitle,
    required this.startTime,
    required this.endTime,
    required this.type,
    this.room,
  });
}

enum ScheduleEventType { lecture, lab, club, personal, break_ }

extension ScheduleEventTypeStyle on ScheduleEventType {
  Color get color {
    switch (this) {
      case ScheduleEventType.lecture:  return const Color(0xFF5B8FD4);
      case ScheduleEventType.lab:      return const Color(0xFF8B6FD4);
      case ScheduleEventType.club:     return const Color(0xFF5EBE8C);
      case ScheduleEventType.personal: return const Color(0xFFD4A017);
      case ScheduleEventType.break_:   return AppColors.textTertiary;
    }
  }

  String get label {
    switch (this) {
      case ScheduleEventType.lecture:  return 'Lecture';
      case ScheduleEventType.lab:      return 'Lab';
      case ScheduleEventType.club:     return 'Club';
      case ScheduleEventType.personal: return 'Personal';
      case ScheduleEventType.break_:   return 'Break';
    }
  }
}

class AttendanceSubject {
  String id;
  String name;
  String shortCode;
  int totalClasses;
  int attendedClasses;

  AttendanceSubject({
    required this.id,
    required this.name,
    required this.shortCode,
    required this.totalClasses,
    required this.attendedClasses,
  });

  double get percentage =>
      totalClasses == 0 ? 0.0 : attendedClasses / totalClasses;

  bool get isSafe    => percentage >= 0.75;
  bool get isWarning => percentage >= 0.65 && percentage < 0.75;
  bool get isDanger  => percentage < 0.65;

  Color get statusColor {
    if (isSafe)    return AppColors.safe;
    if (isWarning) return AppColors.warning;
    return AppColors.danger;
  }
}

class UserProfile {
  String name;
  String enrollmentNumber;
  String branch;
  String email;
  StudentRole role;
  String? instagramHandle;
  String? whatsappNumber;

  UserProfile({
    required this.name,
    required this.enrollmentNumber,
    required this.branch,
    required this.email,
    required this.role,
    this.instagramHandle,
    this.whatsappNumber,
  });
}

// ─────────────────────────────────────────────────────────────
//  SAMPLE DATA
// ─────────────────────────────────────────────────────────────
UserProfile _sampleProfile = UserProfile(
  name: 'Arjun Mehta',
  enrollmentNumber: '0221CS221042',
  branch: 'Computer Science & Engineering',
  email: 'arjun.mehta@college.edu',
  role: StudentRole.cr,
  instagramHandle: '@arjun.mehta',
  whatsappNumber: '+91 98765 43210',
);

List<ScheduleEvent> _sampleEvents = [
  ScheduleEvent(
    id: 'e1',
    title: 'Data Structures & Algorithms',
    subtitle: 'Prof. R. Sharma',
    startTime: const TimeOfDay(hour: 8, minute: 0),
    endTime: const TimeOfDay(hour: 9, minute: 0),
    type: ScheduleEventType.lecture,
    room: 'Room 204',
  ),
  ScheduleEvent(
    id: 'e2',
    title: 'Morning Break',
    startTime: const TimeOfDay(hour: 9, minute: 0),
    endTime: const TimeOfDay(hour: 9, minute: 30),
    type: ScheduleEventType.break_,
  ),
  ScheduleEvent(
    id: 'e3',
    title: 'Operating Systems',
    subtitle: 'Prof. A. Verma',
    startTime: const TimeOfDay(hour: 9, minute: 30),
    endTime: const TimeOfDay(hour: 10, minute: 30),
    type: ScheduleEventType.lecture,
    room: 'Room 301',
  ),
  ScheduleEvent(
    id: 'e4',
    title: 'Networks Lab',
    subtitle: 'Prof. S. Gupta',
    startTime: const TimeOfDay(hour: 11, minute: 0),
    endTime: const TimeOfDay(hour: 13, minute: 0),
    type: ScheduleEventType.lab,
    room: 'Lab 102',
  ),
  ScheduleEvent(
    id: 'e5',
    title: 'Lunch Break',
    startTime: const TimeOfDay(hour: 13, minute: 0),
    endTime: const TimeOfDay(hour: 14, minute: 0),
    type: ScheduleEventType.break_,
  ),
  ScheduleEvent(
    id: 'e6',
    title: 'Coding Club — Sprint Planning',
    subtitle: 'Hackathon Prep Session',
    startTime: const TimeOfDay(hour: 14, minute: 0),
    endTime: const TimeOfDay(hour: 15, minute: 30),
    type: ScheduleEventType.club,
    room: 'Lab 201',
  ),
  ScheduleEvent(
    id: 'e7',
    title: 'DBMS',
    subtitle: 'Prof. K. Singh',
    startTime: const TimeOfDay(hour: 15, minute: 30),
    endTime: const TimeOfDay(hour: 16, minute: 30),
    type: ScheduleEventType.lecture,
    room: 'Room 105',
  ),
];

List<AttendanceSubject> _sampleSubjects = [
  AttendanceSubject(id: 's1', name: 'Data Structures & Algorithms', shortCode: 'DSA',   totalClasses: 28, attendedClasses: 25),
  AttendanceSubject(id: 's2', name: 'Operating Systems',             shortCode: 'OS',    totalClasses: 24, attendedClasses: 15),
  AttendanceSubject(id: 's3', name: 'Computer Networks',             shortCode: 'CN',    totalClasses: 20, attendedClasses: 18),
  AttendanceSubject(id: 's4', name: 'Database Management',           shortCode: 'DBMS',  totalClasses: 22, attendedClasses: 17),
  AttendanceSubject(id: 's5', name: 'Engineering Mathematics',       shortCode: 'MATHS', totalClasses: 30, attendedClasses: 19),
];

// ─────────────────────────────────────────────────────────────
//  HOME PAGE
// ─────────────────────────────────────────────────────────────
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentNavIndex = 2;
  late UserProfile _profile;
  late List<ScheduleEvent> _events;
  late List<AttendanceSubject> _subjects;
  final List<String> _dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  int _selectedDayIndex = 0;

  @override
  void initState() {
    super.initState();
    _profile  = _sampleProfile;
    _events   = List.from(_sampleEvents);
    _subjects = List.from(_sampleSubjects);
    final weekday = DateTime.now().weekday;
    _selectedDayIndex = (weekday <= 6) ? weekday - 1 : 0;
  }

  void _onNavTap(int i) => setState(() => _currentNavIndex = i);

  void _addEvent(ScheduleEvent e) {
    setState(() {
      _events.add(e);
      _events.sort((a, b) {
        final am = a.startTime.hour * 60 + a.startTime.minute;
        final bm = b.startTime.hour * 60 + b.startTime.minute;
        return am.compareTo(bm);
      });
    });
  }

  void _editEvent(ScheduleEvent updated) {
    setState(() {
      final idx = _events.indexWhere((e) => e.id == updated.id);
      if (idx != -1) _events[idx] = updated;
    });
  }

  void _removeEvent(String id) => setState(() => _events.removeWhere((e) => e.id == id));

  void _logAttendance(String sid, bool present) {
    setState(() {
      final idx = _subjects.indexWhere((s) => s.id == sid);
      if (idx != -1) {
        _subjects[idx].totalClasses++;
        if (present) _subjects[idx].attendedClasses++;
      }
    });
  }

  void _undoAttendance(String sid) {
    setState(() {
      final idx = _subjects.indexWhere((s) => s.id == sid);
      if (idx != -1 && _subjects[idx].totalClasses > 0) {
        if (_subjects[idx].attendedClasses > 0) _subjects[idx].attendedClasses--;
        _subjects[idx].totalClasses--;
      }
    });
  }

  void _updateProfile(UserProfile p) => setState(() => _profile = p);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: IndexedStack(
          index: _currentNavIndex,
          children: [
            const _PlaceholderScreen(label: 'Clubs',        icon: Icons.groups_outlined),
            const _PlaceholderScreen(label: 'Academics',    icon: Icons.menu_book_outlined),
            _HomeContent(
              profile: _profile,
              events: _events,
              subjects: _subjects,
              selectedDayIndex: _selectedDayIndex,
              dayLabels: _dayLabels,
              onDaySelected: (i) => setState(() => _selectedDayIndex = i),
              onAddEvent: _addEvent,
              onEditEvent: _editEvent,
              onRemoveEvent: _removeEvent,
              onLogAttendance: _logAttendance,
              onUndoAttendance: _undoAttendance,
              onProfileUpdate: _updateProfile,
            ),
            const _PlaceholderScreen(label: 'Lost & Found', icon: Icons.search_outlined),
            const _PlaceholderScreen(label: 'Sports',       icon: Icons.sports_basketball_outlined),
          ],
        ),
      ),
      bottomNavigationBar: CustomBottomNavBar(currentIndex: _currentNavIndex, onTap: _onNavTap),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  HOME CONTENT
// ─────────────────────────────────────────────────────────────
class _HomeContent extends StatelessWidget {
  final UserProfile profile;
  final List<ScheduleEvent> events;
  final List<AttendanceSubject> subjects;
  final int selectedDayIndex;
  final List<String> dayLabels;
  final ValueChanged<int> onDaySelected;
  final ValueChanged<ScheduleEvent> onAddEvent;
  final ValueChanged<ScheduleEvent> onEditEvent;
  final ValueChanged<String> onRemoveEvent;
  final void Function(String, bool) onLogAttendance;
  final ValueChanged<String> onUndoAttendance;
  final ValueChanged<UserProfile> onProfileUpdate;

  const _HomeContent({
    required this.profile,
    required this.events,
    required this.subjects,
    required this.selectedDayIndex,
    required this.dayLabels,
    required this.onDaySelected,
    required this.onAddEvent,
    required this.onEditEvent,
    required this.onRemoveEvent,
    required this.onLogAttendance,
    required this.onUndoAttendance,
    required this.onProfileUpdate,
  });

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: TopProfileHeader(profile: profile, onProfileUpdate: onProfileUpdate),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: AppColors.border),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            child: WeeklyTimetable(
              events: events,
              dayLabels: dayLabels,
              selectedDayIndex: selectedDayIndex,
              onDaySelected: onDaySelected,
              onAddEvent: onAddEvent,
              onEditEvent: onEditEvent,
              onRemoveEvent: onRemoveEvent,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: AppColors.border),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 0, 0),
            child: AttendanceTracker(
              subjects: subjects,
              onLogAttendance: onLogAttendance,
              onUndoAttendance: onUndoAttendance,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  WIDGET A — TOP PROFILE HEADER
// ─────────────────────────────────────────────────────────────
class TopProfileHeader extends StatelessWidget {
  final UserProfile profile;
  final ValueChanged<UserProfile> onProfileUpdate;

  const TopProfileHeader({super.key, required this.profile, required this.onProfileUpdate});

  void _openProfileSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProfileBottomSheet(profile: profile, onSave: onProfileUpdate),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: () => _openProfileSheet(context),
          child: Container(
            width: 52, height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border, width: 1.5),
              color: AppColors.card,
            ),
            child: const Center(
              child: Icon(Icons.person_outline, color: AppColors.textSecondary, size: 24),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: GestureDetector(
            onTap: () => _openProfileSheet(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  style: const TextStyle(
                    color: AppColors.textPrimary, fontSize: 18,
                    fontWeight: FontWeight.w600, letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                _RoleBadge(role: profile.role),
              ],
            ),
          ),
        ),
        IconButton(
          onPressed: () {},
          icon: const Icon(Icons.notifications_none_outlined, color: AppColors.textSecondary, size: 22),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ],
    );
  }
}

class _RoleBadge extends StatelessWidget {
  final StudentRole role;
  const _RoleBadge({required this.role});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          role.label,
          style: const TextStyle(
            color: AppColors.textSecondary, fontSize: 11,
            fontWeight: FontWeight.w500, letterSpacing: 0.5,
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────
//  PROFILE BOTTOM SHEET
// ─────────────────────────────────────────────────────────────
class ProfileBottomSheet extends StatefulWidget {
  final UserProfile profile;
  final ValueChanged<UserProfile> onSave;

  const ProfileBottomSheet({super.key, required this.profile, required this.onSave});

  @override
  State<ProfileBottomSheet> createState() => _ProfileBottomSheetState();
}

class _ProfileBottomSheetState extends State<ProfileBottomSheet> {
  late TextEditingController _nameCtrl, _enrollCtrl, _branchCtrl, _emailCtrl, _instaCtrl, _waCtrl;
  late StudentRole _selectedRole;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _nameCtrl   = TextEditingController(text: p.name);
    _enrollCtrl = TextEditingController(text: p.enrollmentNumber);
    _branchCtrl = TextEditingController(text: p.branch);
    _emailCtrl  = TextEditingController(text: p.email);
    _instaCtrl  = TextEditingController(text: p.instagramHandle ?? '');
    _waCtrl     = TextEditingController(text: p.whatsappNumber ?? '');
    _selectedRole = p.role;
  }

  @override
  void dispose() {
    for (final c in [_nameCtrl, _enrollCtrl, _branchCtrl, _emailCtrl, _instaCtrl, _waCtrl]) c.dispose();
    super.dispose();
  }

  void _save() {
    widget.onSave(UserProfile(
      name: _nameCtrl.text.trim(),
      enrollmentNumber: _enrollCtrl.text.trim(),
      branch: _branchCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      role: _selectedRole,
      instagramHandle: _instaCtrl.text.trim().isEmpty ? null : _instaCtrl.text.trim(),
      whatsappNumber: _waCtrl.text.trim().isEmpty ? null : _waCtrl.text.trim(),
    ));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(child: Container(width: 40, height: 4,
                decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Center(
              child: Stack(children: [
                Container(
                  width: 72, height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.border, width: 1.5),
                    color: AppColors.card,
                  ),
                  child: const Icon(Icons.person_outline, color: AppColors.textSecondary, size: 32),
                ),
                Positioned(right: 0, bottom: 0,
                  child: Container(
                    width: 24, height: 24,
                    decoration: BoxDecoration(
                      color: AppColors.white, shape: BoxShape.circle,
                      border: Border.all(color: AppColors.surface, width: 2),
                    ),
                    child: const Icon(Icons.add, color: AppColors.background, size: 14),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 24),
            _SectionLabel('Personal Info'), const SizedBox(height: 12),
            _ProfileField(label: 'Full Name',         controller: _nameCtrl,   hint: 'Your name'),
            const SizedBox(height: 10),
            _ProfileField(label: 'Enrollment Number', controller: _enrollCtrl, hint: 'e.g. 0221CS221042'),
            const SizedBox(height: 10),
            _ProfileField(label: 'Branch',            controller: _branchCtrl, hint: 'e.g. Computer Science'),
            const SizedBox(height: 10),
            _ProfileField(label: 'Email',             controller: _emailCtrl,  hint: 'college email'),
            const SizedBox(height: 16),
            _SectionLabel('Role'), const SizedBox(height: 10),
            _RoleSelector(selected: _selectedRole, onChanged: (r) => setState(() => _selectedRole = r)),
            const SizedBox(height: 16),
            _SectionLabel('Social Links'), const SizedBox(height: 12),
            _ProfileField(label: 'Instagram', controller: _instaCtrl, hint: '@handle',         icon: Icons.camera_alt_outlined),
            const SizedBox(height: 10),
            _ProfileField(label: 'WhatsApp',  controller: _waCtrl,    hint: '+91 XXXXX XXXXX', icon: Icons.chat_outlined),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity, height: 48,
              child: TextButton(
                onPressed: _save,
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Save Profile',
                    style: TextStyle(color: AppColors.background, fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// shared helper widgets used in both sheets ───────────────────
class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12,
          fontWeight: FontWeight.w500, letterSpacing: 0.8));
}

class _ProfileField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final IconData? icon;

  const _ProfileField({required this.label, required this.controller, required this.hint, this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textTertiary, fontSize: 11, fontWeight: FontWeight.w500)),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: AppColors.textTertiary, fontSize: 14),
            prefixIcon: icon != null ? Icon(icon, color: AppColors.textTertiary, size: 18) : null,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            filled: true, fillColor: AppColors.card,
            border:        OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.textSecondary)),
          ),
        ),
      ],
    );
  }
}

class _RoleSelector extends StatelessWidget {
  final StudentRole selected;
  final ValueChanged<StudentRole> onChanged;
  const _RoleSelector({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8, runSpacing: 8,
    children: StudentRole.values.map((r) {
      final isSel = r == selected;
      return GestureDetector(
        onTap: () => onChanged(r),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: isSel ? AppColors.white : AppColors.card,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: isSel ? AppColors.white : AppColors.border),
          ),
          child: Text(r.label, style: TextStyle(
            color: isSel ? AppColors.background : AppColors.textSecondary,
            fontSize: 13, fontWeight: isSel ? FontWeight.w600 : FontWeight.w400,
          )),
        ),
      );
    }).toList(),
  );
}

// ─────────────────────────────────────────────────────────────
//  WIDGET B — WEEKLY TIMETABLE
// ─────────────────────────────────────────────────────────────
class WeeklyTimetable extends StatelessWidget {
  final List<ScheduleEvent> events;
  final List<String> dayLabels;
  final int selectedDayIndex;
  final ValueChanged<int> onDaySelected;
  final ValueChanged<ScheduleEvent> onAddEvent;
  final ValueChanged<ScheduleEvent> onEditEvent;
  final ValueChanged<String> onRemoveEvent;

  const WeeklyTimetable({
    super.key,
    required this.events,
    required this.dayLabels,
    required this.selectedDayIndex,
    required this.onDaySelected,
    required this.onAddEvent,
    required this.onEditEvent,
    required this.onRemoveEvent,
  });

  void _showAddSheet(BuildContext context) => showModalBottomSheet(
    context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
    builder: (_) => EventFormBottomSheet(onSave: onAddEvent),
  );

  String _formattedDate() {
    const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    final now = DateTime.now();
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text("Today's Schedule",
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 20,
                      fontWeight: FontWeight.w700, letterSpacing: -0.5)),
              const SizedBox(height: 2),
              Text(_formattedDate(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            ]),
            GestureDetector(
              onTap: () => _showAddSheet(context),
              child: Container(
                width: 36, height: 36,
                decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.add, color: AppColors.textSecondary, size: 20),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: dayLabels.length,
            itemBuilder: (ctx, i) {
              final active = i == selectedDayIndex;
              return GestureDetector(
                onTap: () => onDaySelected(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(right: 8),
                  width: 52,
                  decoration: BoxDecoration(
                    color: active ? AppColors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: active ? AppColors.white : AppColors.border),
                  ),
                  child: Center(child: Text(dayLabels[i], style: TextStyle(
                    color: active ? AppColors.background : AppColors.textSecondary,
                    fontSize: 13, fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                  ))),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        if (events.isEmpty)
          _EmptyTimelineState(onAdd: () => _showAddSheet(context))
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: events.length,
            separatorBuilder: (_, __) => const SizedBox(height: 1),
            itemBuilder: (ctx, i) => _TimelineEventTile(
              event: events[i], isLast: i == events.length - 1,
              onEdit: onEditEvent, onRemove: onRemoveEvent,
            ),
          ),
      ],
    );
  }
}

class _TimelineEventTile extends StatelessWidget {
  final ScheduleEvent event;
  final bool isLast;
  final ValueChanged<ScheduleEvent> onEdit;
  final ValueChanged<String> onRemove;

  const _TimelineEventTile({required this.event, required this.isLast, required this.onEdit, required this.onRemove});

  String _fmtTime(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.period == DayPeriod.am ? "AM" : "PM"}';
  }

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context, backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface, borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          Container(width: 40, height: 4,
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          _SheetOption(icon: Icons.edit_outlined, label: 'Edit Event', onTap: () {
            Navigator.of(ctx).pop();
            showModalBottomSheet(
              context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
              builder: (_) => EventFormBottomSheet(existingEvent: event, onSave: onEdit),
            );
          }),
          Divider(height: 1, color: AppColors.border),
          _SheetOption(icon: Icons.delete_outline, label: 'Remove Event', color: AppColors.danger, onTap: () {
            Navigator.of(ctx).pop();
            onRemove(event.id);
          }),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBreak = event.type == ScheduleEventType.break_;
    return GestureDetector(
      onLongPress: () => _showOptions(context),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 64,
            child: Padding(padding: const EdgeInsets.only(top: 2),
              child: Text(_fmtTime(event.startTime), style: TextStyle(
                color: isBreak ? AppColors.textTertiary : AppColors.textSecondary,
                fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.2,
              )),
            ),
          ),
          SizedBox(width: 24,
            child: Column(children: [
              Container(
                width: 8, height: 8, margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isBreak ? AppColors.border : event.type.color,
                ),
              ),
              if (!isLast)
                Expanded(child: Container(width: 1, margin: const EdgeInsets.symmetric(vertical: 4), color: AppColors.border)),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16, left: 8),
              child: isBreak
                ? Text(event.title, style: const TextStyle(color: AppColors.textTertiary, fontSize: 13, fontStyle: FontStyle.italic))
                : Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.card, borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(children: [
                      Container(
                        width: 3, height: 40, margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(color: event.type.color, borderRadius: BorderRadius.circular(2)),
                      ),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(event.title, style: const TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
                        if (event.subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(event.subtitle!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                        ],
                        const SizedBox(height: 4),
                        Row(children: [
                          _EventChip(event.type.label, event.type.color),
                          if (event.room != null) ...[
                            const SizedBox(width: 6),
                            _EventChip(event.room!, AppColors.textTertiary),
                          ],
                          const Spacer(),
                          Text('${_fmtTime(event.startTime)} - ${_fmtTime(event.endTime)}',
                              style: const TextStyle(color: AppColors.textTertiary, fontSize: 11)),
                        ]),
                      ])),
                    ]),
                  ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _EventChip extends StatelessWidget {
  final String label;
  final Color color;
  const _EventChip(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(4)),
    child: Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600)),
  );
}

class _SheetOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  const _SheetOption({required this.icon, required this.label, required this.onTap, this.color = AppColors.textPrimary});

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: color, size: 20),
    title: Text(label, style: TextStyle(color: color, fontSize: 14)),
    onTap: onTap,
  );
}

class _EmptyTimelineState extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyTimelineState({required this.onAdd});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
    child: Column(children: [
      const Icon(Icons.calendar_today_outlined, color: AppColors.textTertiary, size: 32),
      const SizedBox(height: 12),
      const Text('No events for today', style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
      const SizedBox(height: 8),
      TextButton(onPressed: onAdd, child: const Text('+ Add Event', style: TextStyle(color: AppColors.white, fontSize: 13))),
    ]),
  );
}

// ─────────────────────────────────────────────────────────────
//  EVENT FORM BOTTOM SHEET
// ─────────────────────────────────────────────────────────────
class EventFormBottomSheet extends StatefulWidget {
  final ScheduleEvent? existingEvent;
  final ValueChanged<ScheduleEvent> onSave;
  const EventFormBottomSheet({super.key, this.existingEvent, required this.onSave});

  @override
  State<EventFormBottomSheet> createState() => _EventFormBottomSheetState();
}

class _EventFormBottomSheetState extends State<EventFormBottomSheet> {
  late TextEditingController _titleCtrl, _subtitleCtrl, _roomCtrl;
  late TimeOfDay _startTime, _endTime;
  late ScheduleEventType _type;
  bool get _isEditing => widget.existingEvent != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existingEvent;
    _titleCtrl    = TextEditingController(text: e?.title ?? '');
    _subtitleCtrl = TextEditingController(text: e?.subtitle ?? '');
    _roomCtrl     = TextEditingController(text: e?.room ?? '');
    _startTime    = e?.startTime ?? const TimeOfDay(hour: 9, minute: 0);
    _endTime      = e?.endTime   ?? const TimeOfDay(hour: 10, minute: 0);
    _type         = e?.type      ?? ScheduleEventType.lecture;
  }

  @override
  void dispose() { _titleCtrl.dispose(); _subtitleCtrl.dispose(); _roomCtrl.dispose(); super.dispose(); }

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context, initialTime: isStart ? _startTime : _endTime,
      builder: (ctx, child) => Theme(
        data: ThemeData.dark().copyWith(
          timePickerTheme: const TimePickerThemeData(backgroundColor: AppColors.surface),
          colorScheme: const ColorScheme.dark(primary: AppColors.white, surface: AppColors.surface),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() { if (isStart) _startTime = picked; else _endTime = picked; });
  }

  String _fmt(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.period == DayPeriod.am ? "AM" : "PM"}';
  }

  void _save() {
    if (_titleCtrl.text.trim().isEmpty) return;
    widget.onSave(ScheduleEvent(
      id: widget.existingEvent?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: _titleCtrl.text.trim(),
      subtitle: _subtitleCtrl.text.trim().isEmpty ? null : _subtitleCtrl.text.trim(),
      startTime: _startTime, endTime: _endTime, type: _type,
      room: _roomCtrl.text.trim().isEmpty ? null : _roomCtrl.text.trim(),
    ));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + bottom),
      decoration: BoxDecoration(
        color: AppColors.surface, borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Center(child: Container(width: 40, height: 4,
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 20),
          Text(_isEditing ? 'Edit Event' : 'Add Event',
              style: const TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 20),
          _ProfileField(label: 'Title',    controller: _titleCtrl,    hint: 'e.g. Data Structures'),
          const SizedBox(height: 10),
          _ProfileField(label: 'Subtitle', controller: _subtitleCtrl, hint: 'e.g. Prof. Name (optional)'),
          const SizedBox(height: 10),
          _ProfileField(label: 'Room',     controller: _roomCtrl,     hint: 'e.g. Room 204 (optional)'),
          const SizedBox(height: 16),
          _SectionLabel('Event Type'), const SizedBox(height: 10),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: ScheduleEventType.values.where((t) => t != ScheduleEventType.break_).map((t) {
              final isSel = t == _type;
              return GestureDetector(
                onTap: () => setState(() => _type = t),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: isSel ? t.color : AppColors.card,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: isSel ? t.color : AppColors.border),
                  ),
                  child: Text(t.label, style: TextStyle(
                    color: isSel ? AppColors.background : AppColors.textSecondary,
                    fontSize: 13, fontWeight: isSel ? FontWeight.w600 : FontWeight.w400,
                  )),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          _SectionLabel('Time'), const SizedBox(height: 10),
          Row(children: [
            Expanded(child: GestureDetector(
              onTap: () => _pickTime(true),
              child: _TimePickerDisplay(label: 'Start', time: _fmt(_startTime)),
            )),
            const SizedBox(width: 12),
            Expanded(child: GestureDetector(
              onTap: () => _pickTime(false),
              child: _TimePickerDisplay(label: 'End', time: _fmt(_endTime)),
            )),
          ]),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity, height: 48,
            child: TextButton(
              onPressed: _save,
              style: TextButton.styleFrom(
                backgroundColor: AppColors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(_isEditing ? 'Update Event' : 'Add Event',
                  style: const TextStyle(color: AppColors.background, fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
      ),
    );
  }
}

class _TimePickerDisplay extends StatelessWidget {
  final String label;
  final String time;
  const _TimePickerDisplay({required this.label, required this.time});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.border)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: AppColors.textTertiary, fontSize: 11, fontWeight: FontWeight.w500)),
      const SizedBox(height: 4),
      Text(time,  style: const TextStyle(color: AppColors.textPrimary,   fontSize: 15, fontWeight: FontWeight.w600)),
    ]),
  );
}

// ─────────────────────────────────────────────────────────────
//  WIDGET C — ATTENDANCE TRACKER
// ─────────────────────────────────────────────────────────────
class AttendanceTracker extends StatelessWidget {
  final List<AttendanceSubject> subjects;
  final void Function(String, bool) onLogAttendance;
  final ValueChanged<String> onUndoAttendance;

  const AttendanceTracker({super.key, required this.subjects, required this.onLogAttendance, required this.onUndoAttendance});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(right: 20),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Attendance', style: TextStyle(color: AppColors.textPrimary, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
          Text('${subjects.length} Subjects', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ]),
      ),
      const SizedBox(height: 4),
      const Padding(
        padding: EdgeInsets.only(right: 20),
        child: Text("Tap +/- to log today's class", style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
      ),
      const SizedBox(height: 16),
      SizedBox(
        height: 196,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(right: 20),
          itemCount: subjects.length,
          itemBuilder: (ctx, i) => AttendanceCard(
            subject: subjects[i],
            onPresent: () => onLogAttendance(subjects[i].id, true),
            onAbsent:  () => onLogAttendance(subjects[i].id, false),
            onUndo:    () => onUndoAttendance(subjects[i].id),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.only(right: 20),
        child: Row(children: [
          _LegendItem(color: AppColors.safe,    label: 'more than 75% Safe'),
          const SizedBox(width: 16),
          _LegendItem(color: AppColors.warning, label: '65-74% Watch'),
          const SizedBox(width: 16),
          _LegendItem(color: AppColors.danger,  label: 'less than 65% Critical'),
        ]),
      ),
    ]);
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
    const SizedBox(width: 6),
    Text(label, style: const TextStyle(color: AppColors.textTertiary, fontSize: 11)),
  ]);
}

class AttendanceCard extends StatefulWidget {
  final AttendanceSubject subject;
  final VoidCallback onPresent, onAbsent, onUndo;

  const AttendanceCard({super.key, required this.subject, required this.onPresent, required this.onAbsent, required this.onUndo});

  @override
  State<AttendanceCard> createState() => _AttendanceCardState();
}

class _AttendanceCardState extends State<AttendanceCard> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl  = AnimationController(vsync: this, duration: const Duration(milliseconds: 120));
    _scale = Tween<double>(begin: 1.0, end: 0.96).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  void _pulse() async { await _ctrl.forward(); await _ctrl.reverse(); }

  @override
  Widget build(BuildContext context) {
    final s = widget.subject;
    return ScaleTransition(
      scale: _scale,
      child: Container(
        width: 150, margin: const EdgeInsets.only(right: 12), padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: s.statusColor.withOpacity(0.12), borderRadius: BorderRadius.circular(4)),
              child: Text(s.shortCode, style: TextStyle(color: s.statusColor, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
            ),
            GestureDetector(onTap: () { _pulse(); widget.onUndo(); },
              child: const Icon(Icons.undo, size: 16, color: AppColors.textTertiary)),
          ]),
          const SizedBox(height: 10),
          Center(child: _CircularAttendanceRing(
            percentage: s.percentage, color: s.statusColor,
            label: '${(s.percentage * 100).toStringAsFixed(0)}%',
          )),
          const SizedBox(height: 10),
          Text(s.name.split(' ').take(2).join(' '),
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.w500),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          Text('${s.attendedClasses}/${s.totalClasses} classes',
              style: const TextStyle(color: AppColors.textTertiary, fontSize: 10)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: GestureDetector(
              onTap: () { _pulse(); widget.onAbsent(); },
              child: Container(
                height: 28,
                decoration: BoxDecoration(border: Border.all(color: AppColors.danger.withOpacity(0.4)), borderRadius: BorderRadius.circular(6)),
                child: Center(child: Text('-', style: TextStyle(color: AppColors.danger, fontSize: 16, fontWeight: FontWeight.w300))),
              ),
            )),
            const SizedBox(width: 6),
            Expanded(child: GestureDetector(
              onTap: () { _pulse(); widget.onPresent(); },
              child: Container(
                height: 28,
                decoration: BoxDecoration(border: Border.all(color: AppColors.safe.withOpacity(0.4)), borderRadius: BorderRadius.circular(6)),
                child: Center(child: Text('+', style: TextStyle(color: AppColors.safe, fontSize: 16, fontWeight: FontWeight.w300))),
              ),
            )),
          ]),
        ]),
      ),
    );
  }
}

class _CircularAttendanceRing extends StatelessWidget {
  final double percentage;
  final Color color;
  final String label;
  const _CircularAttendanceRing({required this.percentage, required this.color, required this.label});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 52, height: 52,
    child: Stack(alignment: Alignment.center, children: [
      CustomPaint(
        size: const Size(52, 52),
        painter: _RingPainter(percentage: percentage.clamp(0.0, 1.0), color: color, trackColor: AppColors.border),
      ),
      Text(label, style: const TextStyle(color: AppColors.textPrimary, fontSize: 11, fontWeight: FontWeight.w700)),
    ]),
  );
}

class _RingPainter extends CustomPainter {
  final double percentage;
  final Color color;
  final Color trackColor;
  _RingPainter({required this.percentage, required this.color, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    const sw = 4.0;
    final center = Offset(size.width / 2, size.height / 2);
    final r = (size.width - sw) / 2;
    canvas.drawCircle(center, r,
        Paint()..color = trackColor..style = PaintingStyle.stroke..strokeWidth = sw..strokeCap = StrokeCap.round);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r),
      -math.pi / 2, 2 * math.pi * percentage, false,
      Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = sw..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.percentage != percentage || old.color != color;
}

// ─────────────────────────────────────────────────────────────
//  WIDGET D — CUSTOM BOTTOM NAV BAR
// ─────────────────────────────────────────────────────────────
class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  const CustomBottomNavBar({super.key, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _NavItem(index: 0, currentIndex: currentIndex, inactiveIcon: Icons.groups_outlined,            activeIcon: Icons.groups,            label: 'Clubs',        onTap: onTap),
              _NavItem(index: 1, currentIndex: currentIndex, inactiveIcon: Icons.menu_book_outlined,         activeIcon: Icons.menu_book,         label: 'Academics',    onTap: onTap),
              _NavItem(index: 2, currentIndex: currentIndex, inactiveIcon: Icons.home_outlined,              activeIcon: Icons.home,              label: 'Home',         onTap: onTap, isCenter: true),
              _NavItem(index: 3, currentIndex: currentIndex, inactiveIcon: Icons.manage_search_outlined,     activeIcon: Icons.manage_search,     label: 'Lost & Found', onTap: onTap),
              _NavItem(index: 4, currentIndex: currentIndex, inactiveIcon: Icons.sports_basketball_outlined, activeIcon: Icons.sports_basketball, label: 'Sports',       onTap: onTap),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final int index, currentIndex;
  final IconData inactiveIcon, activeIcon;
  final String label;
  final bool isCenter;
  final ValueChanged<int> onTap;
  const _NavItem({required this.index, required this.currentIndex, required this.inactiveIcon, required this.activeIcon, required this.label, required this.onTap, this.isCenter = false});

  @override
  Widget build(BuildContext context) {
    final active = index == currentIndex;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(index),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Icon(active ? activeIcon : inactiveIcon, key: ValueKey(active),
                color: active ? AppColors.white : AppColors.textTertiary,
                size: isCenter ? 28 : 24),
          ),
          const SizedBox(height: 4),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              color: active ? AppColors.white : AppColors.textTertiary,
              fontSize: 10, fontWeight: active ? FontWeight.w600 : FontWeight.w400, letterSpacing: 0.2,
            ),
            child: Text(label),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  PLACEHOLDER SCREENS
// ─────────────────────────────────────────────────────────────
class _PlaceholderScreen extends StatelessWidget {
  final String label;
  final IconData icon;
  const _PlaceholderScreen({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: AppColors.textTertiary, size: 40),
      const SizedBox(height: 16),
      Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 18, fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      const Text('Coming soon', style: TextStyle(color: AppColors.textTertiary, fontSize: 13)),
    ]),
  );
}
