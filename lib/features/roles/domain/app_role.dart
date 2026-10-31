/// User roles supported in the College Buddy platform.
enum AppRole {
  student,
  clubMember,
  classRep,
  classDr,
  sportsSecretary,
  councilMember,
  admin;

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
        return 'Class Representative';
      case AppRole.classDr:
        return 'Department Representative (DR)';
      case AppRole.sportsSecretary:
        return 'Sports Secretary';
      case AppRole.councilMember:
        return 'Council Member';
      case AppRole.admin:
        return 'Administrator';
    }
  }
}
