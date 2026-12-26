import '../env/app_env.dart';

abstract final class Validators {
  /// Validate official college email
  static String? validateCollegeEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email address is required';
    }

    final trimmed = value.trim().toLowerCase();
    final allowedDomain = AppEnv.allowedEmailDomain.toLowerCase();

    // Check basic email regex format
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address';
    }

    // Check domain restriction: allow student domain (students.vnit.ac.in) or faculty/council domain (vnit.ac.in)
    final isAllowed = trimmed.endsWith('@$allowedDomain') ||
        trimmed.endsWith('@vnit.ac.in');
    if (!isAllowed) {
      return 'Only official @$allowedDomain or @vnit.ac.in emails are allowed';
    }

    return null;
  }

  /// Validate non-empty generic text field
  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  /// Validate the minimum roll number length.
  static String? validateRollNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Roll Number is required';
    }
    final trimmed = value.trim();
    if (trimmed.length < 5) {
      return 'Enter a roll number with at least 5 characters';
    }
    return null;
  }
}
