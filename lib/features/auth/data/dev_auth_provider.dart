import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../profile/domain/class_model.dart';
import '../../profile/domain/department_model.dart';
import '../../profile/domain/profile_model.dart';

const String devUserEmail = 'testuser@students.vnit.ac.in';
const String devUserPassword = 'TestUser@123';

const String devCrEmail = 'crtest@students.vnit.ac.in';
const String devCrPassword = 'CrUser@123';

const String devClubHeadEmail = 'acm.head@students.vnit.ac.in';

const String devSportsSecEmail = 'sports.cse@students.vnit.ac.in';
const String devSportsSecPassword = 'SportsUser@123';

const devUser = User(
  id: 'dev-user-001',
  appMetadata: <String, dynamic>{},
  userMetadata: <String, dynamic>{
    'has_password': true,
    'full_name': 'VNIT Test Student',
  },
  aud: 'authenticated',
  createdAt: '2026-01-01T00:00:00.000Z',
  email: devUserEmail,
);

final devDepartments = [
  const DepartmentModel(
    id: 'dept-cse',
    name: 'Computer Science and Engineering',
    code: 'CSE',
  ),
  const DepartmentModel(
    id: 'dept-ece',
    name: 'Electronics and Communication Engineering',
    code: 'ECE',
  ),
  const DepartmentModel(
    id: 'dept-mech',
    name: 'Mechanical Engineering',
    code: 'MECH',
  ),
];

final devClasses = [
  const ClassModel(
    id: 'cls-cse-3a',
    departmentId: 'dept-cse',
    year: 3,
    section: 'A',
  ),
  const ClassModel(
    id: 'cls-cse-3b',
    departmentId: 'dept-cse',
    year: 3,
    section: 'B',
  ),
  for (final dept in devDepartments)
    for (var year = 1; year <= 5; year++)
      for (final section in const ['A', 'B'])
        if (!(dept.id == 'dept-cse' && year == 3))
          ClassModel(
            id: 'cls-${dept.code.toLowerCase()}-$year${section.toLowerCase()}',
            departmentId: dept.id,
            year: year,
            section: section,
          ),
];

final devProfile = ProfileModel(
  id: 'dev-user-001',
  email: devUserEmail,
  fullName: 'VNIT Test Student',
  rollNo: 'BT21CSE001',
  departmentId: 'dept-cse',
  year: 3,
  classId: 'cls-cse-3a',
  isOnboarded: true,
  department: devDepartments[0],
  classModel: devClasses[0],
);

/// State notifier managing whether dev bypass mode is active
class DevModeNotifier extends StateNotifier<bool> {
  DevModeNotifier() : super(false);

  void loginAsDev() {
    state = true;
  }

  void logout() {
    state = false;
  }
}

final devModeProvider = StateNotifierProvider<DevModeNotifier, bool>((ref) {
  return DevModeNotifier();
});

/// Listenable adapter for GoRouter to re-evaluate routes when dev mode changes
class DevAuthListenable extends ChangeNotifier {
  DevAuthListenable(Ref ref) {
    ref.listen<bool>(devModeProvider, (_, __) {
      notifyListeners();
    });
  }
}

final devAuthListenableProvider = Provider<DevAuthListenable>((ref) {
  return DevAuthListenable(ref);
});
