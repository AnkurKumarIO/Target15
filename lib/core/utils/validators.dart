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

  /// Validate OTP (6 digits)
  static String? validateOtp(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Verification code is required';
    }
    final trimmed = value.trim();
    if (trimmed.length != 6 || int.tryParse(trimmed) == null) {
      return 'Code must be exactly 6 digits';
    }
    return null;
  }

  /// Validate password strength
  static String? validatePassword(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Password is required';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Password must contain at least one uppercase letter';
    }
    if (!RegExp(r'[a-z]').hasMatch(value)) {
      return 'Password must contain at least one lowercase letter';
    }
    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'Password must contain at least one number';
    }
    return null;
  }

  /// Validate password confirmation
  static String? validateConfirmPassword(String? value, String password) {
    if (value == null || value.trim().isEmpty) {
      return 'Please confirm your password';
    }
    if (value != password) {
      return 'Passwords do not match';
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

  /// Validate Roll Number (e.g., BT22CSE045 or similar alphanumeric)
  static String? validateRollNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Roll Number is required';
    }
    final trimmed = value.trim();
    if (trimmed.length < 5) {
      return 'Enter a valid VNIT Roll Number (e.g. BT22CSE045)';
    }
    return null;
  }
}
