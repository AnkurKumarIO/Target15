/// Institute-level roles stored in public.user_roles.
///
/// ## Role layers
///
/// 1. **Institute level** (this enum, `user_roles` table)
///    - [admin] — system administrator, super-user
///    - [councilMember] — Student Council member (institute-wide)
///    - [studentMentor] — Student Mentor (institute-wide, appointed by SC)
///    - [student] — every registered user (auto-assigned on signup)
///    - [clubMember] — belongs to a club; scope_id = club UUID
///
/// 2. **Department level** (`department_council_members` table)
///    Posts: 'dr', 'adr', 'tnp_rep', 'sports_secretary', 'cr', or any
///    custom string. Managed via [DeptCouncilMemberModel].
///    Read via [UserRolesState.deptCouncilRoles].
///
/// 3. **Club level** (`club_members` table)
///    role IN ('head', 'core_member', 'member') plus can_post /
///    can_manage_members flags. Not represented in this enum.
///
/// ## Deprecated values
/// [classRep], [classDr], [sportsSecretary] remain in the enum for
/// backwards compatibility with existing rows in `user_roles` and older
/// app versions.  New code must use `department_council_members` instead.
/// First-year CRs are the only active users of [classRep] in `user_roles`.
enum AppRole {
  /// Every registered student. Auto-assigned on signup.
  student,

  /// Member of a club. scope_id = club UUID.
  clubMember,

  /// Student Council member (institute-wide).
  councilMember,

  /// Student Mentor (institute-wide, appointed by Student Council).
  studentMentor,

  /// System administrator. Super-user — bypasses all permission checks.
  admin,

  // ── Deprecated ─────────────────────────────────────────────────────────────
  // The values below are kept for backwards compat only.
  // Department-level roles now live in department_council_members.
  // Exception: classRep is still used for first-year CRs (year == 1) who
  // have no department council above them.

  /// @deprecated Use department_council_members post='cr' instead.
  /// Still active for year-1 (first-year) CRs.
  classRep,

  /// @deprecated Use department_council_members post='dr' instead.
  classDr,

  /// @deprecated Use department_council_members post='sports_secretary' instead.
  sportsSecretary;

  // ── Serialisation ───────────────────────────────────────────────────────────

  static AppRole fromString(String value) {
    switch (value.toLowerCase()) {
      case 'club_member':
        return AppRole.clubMember;
      case 'class_rep':
        return AppRole.classRep;
      case 'class_dr':
        return AppRole.classDr;
      case 'sports_secretary':
        return AppRole.sportsSecretary;
      case 'council_member':
        return AppRole.councilMember;
      case 'student_mentor':
        return AppRole.studentMentor;
      case 'admin':
        return AppRole.admin;
      case 'student':
      default:
        return AppRole.student;
    }
  }

  String toDbValue() {
    switch (this) {
      case AppRole.student:
        return 'student';
      case AppRole.clubMember:
        return 'club_member';
      case AppRole.classRep:
        return 'class_rep';
      case AppRole.classDr:
        return 'class_dr';
      case AppRole.sportsSecretary:
        return 'sports_secretary';
      case AppRole.councilMember:
        return 'council_member';
      case AppRole.studentMentor:
        return 'student_mentor';
      case AppRole.admin:
        return 'admin';
    }
  }

  String get displayName {
    switch (this) {
      case AppRole.student:
        return 'Student';
      case AppRole.clubMember:
        return 'Club Member';
      case AppRole.classRep:
        return 'Class Representative (Year 1)';
      case AppRole.classDr:
        return 'Department Representative (DR)';
      case AppRole.sportsSecretary:
        return 'Sports Secretary';
      case AppRole.councilMember:
        return 'Council Member';
      case AppRole.studentMentor:
        return 'Student Mentor';
      case AppRole.admin:
        return 'Administrator';
    }
  }
}
